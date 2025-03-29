#!/bin/bash -l

#SBATCH -J csf.cpd.spr.104
#SBATCH -N 1
#SBATCH -p spr1tb
#SBATCH -t 02:00:00
#SBATCH --cpu-freq=2400000-2400000:performance
#SBATCH --output=%x.%j.output
#SBATCH --export=NONE

unset SLURM_EXPORT_ENV

module purge
module load likwid
module load intel mkl

if [ -z "$TENSORDIR" ]; then
    echo -e "No dataset directory given."
    exit 1
fi
if [ -z "$RUN_DIR" ]; then
    echo -e "No run directory given."
    exit 1
fi
if [ -z "$RES_DIR" ]; then
    echo -e "No result directory given."
    exit 1
fi

NAME="${SLURM_JOB_NAME}"
OUTF="${RES_DIR}/${NAME}.csv"
TMPF="${RUN_DIR}/.${NAME}.${SLURM_JOB_ID}.tmp"

if [ -z "$TILES" ]; then
    echo -e "No TILE parameter given. Assume no tiling."
fi
TILEFLAG=""
TILEV="0"
if [[ "$TILES" == "1" ]]; then
    TILEFLAG="--tile"
    NAME="${NAME}.tile"
    TILEV="1"
fi

CORES=`echo ${NAME} | awk -F'.' '{print $4}'`
NNUMA=`numactl -H | head -n 1 | awk '{print $2}'`
CORES_PER_NUMA="$((CORES/NNUMA))"
AFFINITY_STR=""
if [[ "${CORES_PER_NUMA}" == "0" ]]; then
    # all cores on first NUMA domain
    AFFINITY_STR="E:M0:${CORES}"
else
    # spread evenly across NUMA domains
    for nid in `seq 0 $((NNUMA - 1))`; do
        AFFINITY_STR+="E:M${nid}:${CORES_PER_NUMA}@"
    done
    AFFINITY_STR=${AFFINITY_STR::-1}
fi

if [ -z "$TENS" ]; then
  TENS="lbnl nips uber chicago vast darpa enron nell-2 fb-m flickr-4d delicious-4d nell-1 amazon"
fi
REPETITIONS=5
ITERS=100

echo "#tensor,threads,mode,storage[MB],conversion[s],tiles,iters,t_tot[s]" >> ${OUTF}
for tens in `echo $TENS`; do
    LOGF="${RUN_DIR}/${NAME}.${tens}.log"
    MODES=`head -n 2 ${TENSORDIR}/${tens}.head | tail -n 1`
    if [ -z "$MODE_S" ]; then
        MODE_S=0
    fi
    if [ -z "$MODE_E" ]; then
        MODE_E=$((MODES - 1))
    fi
    #for mode in `seq 0 $((MODES - 1))`; do
    for mode in `seq $MODE_S $MODE_E`; do
        zerobased=""
        echo "$tens $cmd $ITERS" | tee -a ${LOGF}
        for rep in `seq 1 $REPETITIONS`; do
            echo "$tens $cmd $ITERS $rep" | tee -a ${LOGF}
            srun likwid-pin -q -m -C ${AFFINITY_STR} ${RUN_DIR}/build/intel/bin/splatt bench -a csf $TILEFLAG -n $mode -i $ITERS -r 16 -t $CORES ${TENSORDIR}/${tens}.tns | tee ${TMPF}
            runtime=`cat ${TMPF} | grep "its" | awk '{print substr($4,2,length($4)-3)}'`
            storage=`cat ${TMPF} | grep "CSF-STORAGE" | awk '{print substr($2,1,length($2)-2)}'`
            cnvsn=`cat ${TMPF} | grep "CSF conversion time" | tr -d '(s)' | awk '{print $4}'`
            cat ${TMPF} >> ${LOGF}
            echo "$tens,$CORES,$mode,$storage,$cnvsn,$TILEV,$ITERS,$runtime" >> ${OUTF}
        done
    done
done

rm ${TMPF}

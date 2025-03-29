#!/bin/bash -l

#SBATCH -J hicoo.cpd.spr.104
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
if [ -z "$SBLK" ]; then
    echo -e "No block size given. Assume 14."
    SBLK=14
fi


NAME="${SLURM_JOB_NAME}"
OUTF="${RES_DIR}/${NAME}.csv"
TMPF="${RUN_DIR}/.${NAME}.${SLURM_JOB_ID}.tmp"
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
BLK=7

echo "#tensor,threads,mode,storage[MB],conversion[s],iters,bsize,sbsize,titer[s]" >> ${OUTF}
for tens in `echo $TENS`; do
    LOGF="${RUN_DIR}/${NAME}.${tens}.log"
    MODES=`head -n 2 ${TENSORDIR}/${tens}.stns | tail -n 1`
    for mode in `seq 0 $((MODES - 1))`; do
        zerobased=""
        echo "$tens $cmd" | tee -a ${LOGF}
        for rep in `seq 1 $REPETITIONS`; do
            echo "$tens $cmd $ITERS $rep" | tee -a ${LOGF}
            srun likwid-pin -q -m -C ${AFFINITY_STR} ${RUN_DIR}/build/examples/mttkrp_hicoo -i ${TENSORDIR}/${tens}.stns -m $mode -d -1 -t $CORES -b $BLK -k $SBLK | tee ${TMPF}
            runtime=`cat ${TMPF} | grep "CPU\s\+SpTns\s\+MTTKRP" | awk '{print $4}'`
            iters=`cat ${TMPF} | grep "niters" | awk '{print $2}'`
            storage=`cat ${TMPF} | grep "HiCOO-STORAGE" | awk -F'=' '{print $2}' | awk -F'MB' '{print $1}'`
            conversion=`cat ${TMPF} | grep "Convert HiCOO" | awk '{print $3}'`
            cat ${TMPF} >> ${LOGF}
            echo "$tens,$CORES,$mode,$storage,$conversion,$iters,$BLK,$SBLK,$runtime" >> ${OUTF}
        done
    done
done
rm ${TMPF}

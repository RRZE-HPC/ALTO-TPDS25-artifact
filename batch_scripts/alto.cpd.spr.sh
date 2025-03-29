#!/bin/bash -l

#SBATCH -J alto.cpd.spr.104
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
OUTF="${NAME}.csv"
TMPF=".${NAME}.${SLURM_JOB_ID}.tmp"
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
  TENS="lbnl nips uber chicago vast darpa enron fb-m nell-2 flickr-4d delicious-4d nell-1 amazon"
fi
REPETITIONS=1
SEEDS="47 97 149 193 239"
ITERS=100

echo "TENS=$TENS,TENSORDIR=$TENSORDIR,RUN_DIR=$RUN_DIR,RES_DIR=$RES_DIR"
echo "#tensor,threads,mode,iters,format_storage[B],t_setup[s],t_lin[s],t_sort[s],t_oidx[s],t_prtn[s],t_crtn[s],t_alto[s]" >> ${RES_DIR}/${OUTF}
for tens in `echo $TENS`; do
    LOGF="${NAME}.${tens}.log"
    MODES=`head -n 2 ${TENSORDIR}/${tens}.head | tail -n 1`
    for mode in `seq 0 $((MODES - 1))`; do
        zerobased=""
        if [[ "$tens" == "lbnl" ]] || [[ "$tens" == "amazon" ]] || [[ "$tens" == "flickr-4d" ]] || [[ "$tens" == "delicious-4d" ]] || [[ "$tens" == "nell-1" ]] ; then
            cmd="cpd128-fp"
        else
            cmd="cpd64-fp"
        fi
        echo "$tens $cmd $ITERS" | tee -a ${RUN_DIR}/${LOGF}
        for rep in `seq 1 $REPETITIONS`; do
            for SEED in `echo $SEEDS`; do
                echo "$tens $cmd $ITERS $rep" | tee -a ${RUN_DIR}/${LOGF}
                srun likwid-pin -q -m -C ${AFFINITY_STR} ${RUN_DIR}/$cmd --model ALS ${zerobased} --rank 16 -m 300 -t $mode -x $SEED -i ${TENSORDIR}/${tens}.tns -p | tee ${RUN_DIR}/${TMPF}
                tprtn=`cat ${RUN_DIR}/${TMPF} | grep "prtn time" | awk '{print $5}'`
                tcrtn=`cat ${RUN_DIR}/${TMPF} | grep "creation time" | awk '{print $4}'`
                tsetup=`cat ${RUN_DIR}/${TMPF} | grep "ALTO: setup time" | awk '{print $5}'`
                tlinear=`cat ${RUN_DIR}/${TMPF} | grep "ALTO: Linearization time" | awk '{print $5}'`
                tsort=`cat ${RUN_DIR}/${TMPF} | grep "ALTO: sort time" | awk '{print $5}'`
                toidx=`cat ${RUN_DIR}/${TMPF} | grep "ALTO: oidx time" | awk '{print $5}'`
                storage=`cat ${RUN_DIR}/${TMPF} | grep "Alto format storage:" | awk '{print $4}'`
                runtime=`cat ${RUN_DIR}/${TMPF} | tail -n 1 | awk '{print $3}'`
                cat ${RUN_DIR}/${TMPF} >> ${RUN_DIR}/${LOGF}
                echo "$tens,$CORES,$mode,$ITERS,$storage,$tsetup,$tlinear,$tsort,$toidx,$tprtn,$tcrtn,$runtime" >> ${RES_DIR}/${OUTF}
            done
        done
    done
done
rm ${RUN_DIR}/${TMPF}

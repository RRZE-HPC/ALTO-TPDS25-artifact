#!/bin/bash -l

#SBATCH -J stef.cpd.spr.104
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
CORES=`echo ${NAME} | awk -F'.' '{print $4}'`
NNUMA=`numactl -H | head -n 1 | awk '{print $2}'`
CORES_PER_NUMA="$((CORES/NNUMA))"
L3_CACHESIZE=113246208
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
  TENS="lbnl nips uber chicago vast darpa enron nell-2 fb-m flickr-4d delicious-4d nell-1"
fi
REPETITIONS=5
RANKS=16

echo "#tensor,threads,ranks,mode1[s],mode2[s],mode3[s],mode4[s],mode5[s],sorting[s],conversion[s],storage[B],memoization[B],iters,t_tot[s]" >> ${OUTF}

for tens in `echo $TENS`; do
    LOGF="${RUN_DIR}/${NAME}.${tens}.log"
    MODES=`head -n 2 ${TENSORDIR}/${tens}.head | tail -n 1`
    
    echo "$tens $cmd" | tee -a ${LOGF}
    for rep in `seq 1 $REPETITIONS`; do
        echo "$tens $cmd $rep" | tee -a ${LOGF}
        srun likwid-pin -q -m -C ${AFFINITY_STR} ${RUN_DIR}/bin/STeF.exe ${TENSORDIR}/${tens}.tns $RANKS  $L3_CACHESIZE | tee ${TMPF}
        time_m1=`cat ${TMPF} | grep "Time Mode 0:" | awk '{print $NF}'`
        time_m2=`cat ${TMPF} | grep "Time Mode 1:" | awk '{print $NF}'`
        if [ -z "$time_m2" ]; then
            time_m2=0.0
        fi
        time_m3=`cat ${TMPF} | grep "Time Mode 2:" | awk '{print $NF}'`
        if [ -z "$time_m3" ]; then
            time_m3=0.0
        fi
        time_m4=`cat ${TMPF} | grep "Time Mode 3:" | awk '{print $NF}'`
        if [ -z "$time_m4" ]; then
            time_m4=0.0
        fi
        time_m5=`cat ${TMPF} | grep "Time Mode 4:" | awk '{print $NF}'`
        if [ -z "$time_m5" ]; then
            time_m5=0.0
        fi
        time_sort=`cat ${TMPF} | grep "time for sorting COO" | awk '{print $NF}'`
        time_conv=`cat ${TMPF} | grep "time for COO->CSF conversion" | awk '{print $NF}'`
        storage=`cat ${TMPF} | grep "space requirement of the CSF in bytes" | awk '{print $NF}'`
        memoization=`cat ${TMPF} | grep "Additional space requirement for the intermediate tensors in bytes" | awk '{print $NF}'`
        iters=`cat ${TMPF} | grep "Num iterations" | awk '{print $NF}'`
        runtime=`cat ${TMPF} | grep "Total Intermediate .* MTTKRP time" | awk '{print $NF}'`
        
        cat ${TMPF} >> ${LOGF}
        echo "$tens,$CORES,$RANKS,$time_m1,$time_m2,$time_m3,$time_m4,$time_m5,$time_sort,$time_conv,$storage,$memoization,$iters,$runtime" >> ${OUTF}
    done
done

rm ${TMPF}

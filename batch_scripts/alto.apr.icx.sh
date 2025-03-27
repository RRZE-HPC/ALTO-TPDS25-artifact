#!/bin/bash -l

#SBATCH -J alto.apr.icx.72
#SBATCH -N 1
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
  TENS="lbnl nips uber chicago darpa enron lanl2"
fi
if [ -z "$BINS" ]; then
    BINS="otf pre"
fi
REPETITIONS=1
SEEDS="47 97 149 193 239"
OUTER_ITS=100
INNER_ITS=10

echo -n "#tensor,threads,type,t_pre[s],t_apr[s],t_pi[s],t_phi[s],t_post[s],t_m1[s],t_m2[s],t_m3[s],t_m4[s],t_m5[s]," >> ${OUTF}
echo -n "nOuterIters,nInnerIters,nIters_m1,nIters_m2,nIters_m3,nIters_m4,nIters_m5,logLikelihood," >> ${OUTF}
echo "fit,errorNorm,maxOuterIters,maxInnerIters,KRPcomp,tPerIter[s]" >> ${OUTF}

for tens in `echo $TENS`; do
    for bin in `echo $BINS`; do
        LOGF="${RUN_DIR}/${NAME}.${tens}.${bin}.log"
        zerobased=""
        if [[ "$tens" == "lbnl" ]] || [[ "$tens" == "amazon" ]] || [[ "$tens" == "flickr-4d" ]] || [[ "$tens" == "delicious-4d" ]] || [[ "$tens" == "nell-1" ]] ; then
            cmd=`echo cpd128-i32${bin}`
        else
            cmd=`echo cpd64-i32${bin}`
        fi
        echo "$tens $cmd $INNER_ITS" | tee -a ${LOGF}
        for rep in `seq 1 $REPETITIONS`; do
            for SEED in `echo $SEEDS`; do
                echo "$tens $cmd $INNER_ITS $rep" | tee -a ${LOGF}
                echo "srun likwid-pin -q -m -C ${AFFINITY_STR} ${RUN_DIR}/$cmd --model APR ${zerobased} --rank 16 -m $OUTER_ITS -n $INNER_ITS -x $SEED -i ${TENSORDIR}/${tens}.tns -p | tee ${TMPF}"
                srun likwid-pin -q -m -C ${AFFINITY_STR} ${RUN_DIR}/$cmd --model APR ${zerobased} --rank 16 -m $OUTER_ITS -n $INNER_ITS -x $SEED -i ${TENSORDIR}/${tens}.tns -p | tee ${TMPF}
                tsv_line=`tail -n 1 ${TMPF}`
                csv_line=`echo $tsv_line | sed -e "s/\s\+/,/g"`
                cat ${TMPF} >> ${LOGF}
                echo "$tens,$CORES,$cmd,$csv_line" >> ${OUTF}
            done
        done
    done
done

rm ${TMPF}

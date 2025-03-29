#!/bin/bash -l

#SBATCH -J sparten.apr.spr.104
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
SEEDS="47 97 149 193 239"
ITERS=100
INNER_ITS=10
echo "#tensor,threads,compute_time,kruskal_generation_time,offset_time,weight_distribution_time,pi_time,phi_time,mult_update_time,normalize_time,kkt_error_norm_time,permute_time,t_m1,t_m2,t_m3,t_m4,t_m5,kkt-violation,log-likelihood,outer_iters,inner_iters,runtime" >> $OUTF
for tens in `echo $TENS`; do
    LOGF="${RUN_DIR}/${NAME}.${tens}.log"
    idxbase="--index-base 1"
    innerit=$INNER_ITS
    for seed in `echo $SEEDS`; do
        srun likwid-pin -q -m -c ${AFFINITY_STR} \
        ${RUN_DIR}/openmp/bin/Sparten_main \
            ${idxbase} \
            --mu-eps 1e-10 \
            --input ${TENSORDIR}/${tens}.stns \
            --maxinneriters $innerit \
            --maxiters $ITERS \
            --rank 16 \
            --mu-kappa 1e-2 \
            --mu-kappatol 1e-10 \
            --output ${tens}.${innerit}.${SLURM_JOB_ID}.out \
            --precision 16 \
            --global-ordinal-type int64 \
            --sparse-value-type int32 \
            --kruskal-value-type double \
            --seed $seed \
            --scheduling static \
            --method Multiplicative-Update \
            --tol 0 \
            --printitn 10 \
            --log-level 2 --log-file $TMPF --debug
            # > ${TMPF}
        ### DEBUG mode ###
        tot_time=`cat $TMPF | grep "CP-APR Multiplicative Update" | awk '{print $7}'`
        t_offset=`cat $TMPF | grep "Offset:" | awk '{print $2}'`
        t_distr_weight=`cat $TMPF | grep "Distribute Weights:" | awk '{print $3}'`
        t_pi=`cat $TMPF | grep "Compute Pi:" | awk '{print $3}'`
        t_phi=`cat $TMPF | grep "compute_phi():" | awk 'BEGIN {sum=0.0} {sum=sum + $3} END {print sum}'`
        t_mult_update=`cat $TMPF | grep "Multiplicative Update:" | awk '{print $3}'`
        t_normalize=`cat $TMPF | grep "Normalize:" | awk '{print $2}'`
        t_kkt_error=`cat $TMPF | grep "KKT Error Norm:" | awk '{print $4}'`
        t_permute=`cat $TMPF | grep "Permute:" | awk '{print $2}'`
        t_m1=`cat $TMPF | grep "Computing Mode 0:" | awk '{print $4}'`
        if [ -z "$t_m1" ]; then t_m1=0.00; fi
        t_m2=`cat $TMPF | grep "Computing Mode 1:" | awk '{print $4}'`
        if [ -z "$t_m2" ]; then t_m2=0.00; fi
        t_m3=`cat $TMPF | grep "Computing Mode 2:" | awk '{print $4}'`
        if [ -z "$t_m3" ]; then t_m3=0.00; fi
        t_m4=`cat $TMPF | grep "Computing Mode 3:" | awk '{print $4}'`
        if [ -z "$t_m4" ]; then t_m4=0.00; fi
        t_m5=`cat $TMPF | grep "Computing Mode 4:" | awk '{print $4}'`
        if [ -z "$t_m5" ]; then t_m5=0.00; fi
        kruskal=`cat $TMPF | grep -A 1 "Entering KruskalTensor::normalize" | grep "Completed" | awk '{print $2}'`
        t_kruskal=`echo ${kruskal:1:-2}`

        results=`cat $TMPF | grep -A 1 "Computational cost" | tail -n 1`
        ### --DEBUG mode-- ###

        echo $results
        runtime=`echo $results | awk '{print $4}'`
        kkt=`echo $results | awk '{print $2}'`
        logl=`echo $results | awk '{print $3}'`
        echo "$tens,$CORES,$tot_time,$t_kruskal,$t_offset,$t_distr_weight,$t_pi,$t_phi,$t_mult_update,$t_normalize,$t_kkt_error,$t_permute,$t_m1,$t_m2,$t_m3,$t_m4,$t_m5,$kkt,$logl,$ITERS,$innerit,$runtime" >> $OUTF

        echo "=================${tens}=========================" >> $LOGF
        cat $TMPF >> $LOGF
        echo "=================================================" >> $LOGF
        rm ${tens}.${innerit}.${SLURM_JOB_ID}.out
    done
done

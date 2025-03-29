#!/usr/bin/bash
set -e

ARCH=$1
if [ -z "$ARCH" ]; then
    >&2 echo "No architecture given. Specify 'icx' for for Ice Lake or 'spr' for Sapphire Rapids."
    exit 1
fi
if [[ "$ARCH" == "icx" ]]; then
    CORES=72
    TENSORS="lbnl nips uber chicago vast darpa enron lanl2 fb-m nell-2 flickr-4d delicious-4d nell-1 amazon"
    TENSORS_STEF="lbnl nips uber chicago vast darpa enron lanl2 fb-m nell-2 flickr-4d delicious-4d nell-1"
    TENSORS_CPAPR="lbnl nips uber chicago darpa enron lanl2"
elif [[ "$ARCH" == "spr" ]]; then
    CORES=104
    TENSORS="lbnl nips uber chicago vast darpa enron lanl2 fb-m nell-2 flickr-4d delicious-4d nell-1 amazon patents reddit"
    TENSORS_STEF="lbnl nips uber chicago vast darpa enron lanl2 fb-m nell-2 flickr-4d delicious-4d nell-1"
    TENSORS_CPAPR="lbnl nips uber chicago darpa enron lanl2 reddit"
    TENSORS_LIKWID="lbnl darpa enron reddit"
else
    >&2 echo "Architecture code invalid. Specify 'icx' for for Ice Lake or 'spr' for Sapphire Rapids."
    exit 1
fi
# ----------- Paths -----------
CUR_DIR=`pwd`
ROOT_DIR=`pwd`/..
DATA_DIR=$ROOT_DIR/data

TENSORS="nips uber lbnl"
TENSORS_SPLATT="nips uber"
TENSORS_STEF="nips uber lbnl"
TENSORS_CPAPR="nips uber lbnl"
if [[ "$ARCH" == "spr" ]]; then
    TENSORS_LIKWID="lbnl"
fi

# ----------- Gather measurements -----------
# ------------------------------
# ----------- CP-ALS -----------
RES_DIR=$CUR_DIR/results_cpals
mkdir -p $RES_DIR
# ALTO
DEPENDENCIES=""
for tensor in `echo $TENSORS`; do
    if [ ! -f $DATA_DIR/$tensor.tns ]; then
        echo "Dataset $tensor not in data directory. Skip..."
    else
        DEPENDENCIES=${DEPENDENCIES}:`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ALTO",RES_DIR="$RES_DIR" ./batch_scripts/alto.cpd.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
    fi
done
sbatch -d afterany${DEPENDENCIES} --export LOGFILE_MATCH="alto.cpd.${ARCH}.${CORES}.*.output",RES_DIR="$RES_DIR",FILE="$RES_DIR/alto.cpd.${ARCH}.${CORES}.csv" ./batch_scripts/cleanup.sh


## ParTI - COO, HICOO_10, HICOO_14
DEPENDENCIES_COO=""
DEPENDENCIES_HICOO10=""
DEPENDENCIES_HICOO14=""
for tensor in `echo $TENSORS`; do
    if [ ! -f $DATA_DIR/$tensor.tns ]; then
        echo "Dataset $tensor not in data directory. Skip..."
    else
        if [ ! -f $DATA_DIR/$tensor.stns ]; then
            # Create stns
            cp $DATA_DIR/$tensor.head $DATA_DIR/$tensor.stns
            cat $DATA_DIR/$tensor.tns >> $DATA_DIR/$tensor.stns
            TENSOR_DEP_COO=`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ParTI",RES_DIR="$RES_DIR" ./batch_scripts/parti.coo.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
            if [[ "$tensor" != "lbnl" ]] && [[ "$tensor" != "vast" ]] && [[ "$tensor" != "lanl2" ]]; then
                TENSOR_DEP_HICOO10=`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ParTI",RES_DIR="$RES_DIR",SBLK="10" ./batch_scripts/parti.hicoo.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
                TENSOR_DEP_HICOO14=`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ParTI",RES_DIR="$RES_DIR",SBLK="14" ./batch_scripts/parti.hicoo.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
                sbatch -d afterany:${TENSOR_DEP_COO}:${TENSOR_DEP_HICOO10}:${TENSOR_DEP_HICOO14} --export TENS_PATH="${DATA_DIR}/${tensor}" ./batch_scripts/remove_stns.sh
            else
                sbatch -d afterany:${TENSOR_DEP_COO} --export TENS_PATH="${DATA_DIR}/${tensor}" ./batch_scripts/remove_stns.sh
            fi
        else
            TENSOR_DEP_COO=`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ParTI",RES_DIR="$RES_DIR" ./batch_scripts/parti.coo.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
            if [[ "$tensor" != "lbnl" ]] && [[ "$tensor" != "vast" ]] && [[ "$tensor" != "lanl2" ]]; then
                TENSOR_DEP_HICOO10=`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ParTI",RES_DIR="$RES_DIR",SBLK="10" ./batch_scripts/parti.hicoo.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
                TENSOR_DEP_HICOO14=`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ParTI",RES_DIR="$RES_DIR",SBLK="14" ./batch_scripts/parti.hicoo.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
            fi
        fi
        DEPENDENCIES_COO=${DEPENDENCIES}:${TENSOR_DEP_COO}
        DEPENDENCIES_HICOO10=${DEPENDENCIES}:${TENSOR_DEP_HICOO10}
        DEPENDENCIES_HICOO14=${DEPENDENCIES}:${TENSOR_DEP_HICOO14}
    fi
done
sbatch -d afterany${DEPENDENCIES_COO} --export LOGFILE_MATCH="coo.cpd.${ARCH}.${CORES}.*.output",RES_DIR="$RES_DIR",FILE="$RES_DIR/coo.cpd.${ARCH}.${CORES}.csv" ./batch_scripts/cleanup.sh
sbatch -d afterany${DEPENDENCIES_HICOO10}${DEPENDENCIES_HICOO14} --export LOGFILE_MATCH="hicoo.cpd.${ARCH}.${CORES}.*.output",RES_DIR="$RES_DIR",FILE="$RES_DIR/hicoo.cpd.${ARCH}.${CORES}.csv" ./batch_scripts/cleanup.sh

## SPLATT - CSF
DEPENDENCIES=""
for tensor in `echo $TENSORS_SPLATT`; do
    if [ ! -f $DATA_DIR/$tensor.tns ]; then
        echo "Dataset $tensor not in data directory. Skip..."
    else
        DEPENDENCIES=${DEPENDENCIES}:`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/splatt",RES_DIR="$RES_DIR",TILES="0" ./batch_scripts/splatt.csf.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
        DEPENDENCIES=${DEPENDENCIES}:`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/splatt",RES_DIR="$RES_DIR",TILES="1" ./batch_scripts/splatt.csf.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
    fi
done
sbatch -d afterany${DEPENDENCIES} --export LOGFILE_MATCH="csf.cpd.${ARCH}.${CORES}.*.output",RES_DIR="$RES_DIR",FILE="$RES_DIR/csf.cpd.${ARCH}.${CORES}.csv" ./batch_scripts/cleanup.sh


## STeF
DEPENDENCIES=""
for tensor in `echo $TENSORS_STEF`; do
    if [ ! -f $DATA_DIR/$tensor.tns ]; then
        echo "Dataset $tensor not in data directory. Skip..."
    else
        DEPENDENCIES=${DEPENDENCIES}:`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/STeF",RES_DIR="$RES_DIR" ./batch_scripts/stef.cpd.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
    fi
done
sbatch -d afterany${DEPENDENCIES} --export LOGFILE_MATCH="stef.cpd.${ARCH}.${CORES}.*.output",RES_DIR="$RES_DIR",FILE="$RES_DIR/stef.cpd.${ARCH}.${CORES}.csv" ./batch_scripts/cleanup.sh


# ------------------------------
# ----------- CP-ALS -----------
RES_DIR=$CUR_DIR/results_cpapr
mkdir -p $RES_DIR

# ALTO
DEPENDENCIES=""
for tensor in `echo $TENSORS_CPAPR`; do
    if [ ! -f $DATA_DIR/$tensor.tns ]; then
        echo "Dataset $tensor not in data directory. Skip..."
    else
        DEPENDENCIES=${DEPENDENCIES}:`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ALTO",RES_DIR="$RES_DIR" ./batch_scripts/alto.apr.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
    fi
done
sbatch -d afterany${DEPENDENCIES} --export LOGFILE_MATCH="alto.apr.${ARCH}.${CORES}.*.output",RES_DIR="$RES_DIR",FILE="$RES_DIR/alto.apr.${ARCH}.${CORES}.csv" ./batch_scripts/cleanup.sh
if [ ! -z "$TENSORS_LIKWID" ]; then
    # Do likwid-perfctr runs for SPR
    for tensor in `echo $TENSORS_LIKWID`; do
        if [ ! -f $DATA_DIR/$tensor.tns ]; then
            echo "Dataset $tensor not in data directory. Skip..."
        else
            DEPENDENCIES=${DEPENDENCIES}:`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/ALTO",RES_DIR="$RES_DIR" ./batch_scripts/alto.apr.likwid.sh | grep "^Submitted" | cut -f 4 -d ' '`
        fi
    done
sbatch -d afterany${DEPENDENCIES} --export LOGFILE_MATCH="alto.apr.likwid.${ARCH}.${CORES}.*.output",RES_DIR="$RES_DIR",FILE="$RES_DIR/alto.apr.likwid.${ARCH}.${CORES}.csv" ./batch_scripts/cleanup.sh
fi

# SparTen
DEPENDENCIES=""
for tensor in `echo $TENSORS_CPAPR`; do
    if [ ! -f $DATA_DIR/$tensor.tns ]; then
        echo "Dataset $tensor not in data directory. Skip..."
    else
        if [ ! -f $DATA_DIR/$tensor.stns ]; then
            # Create stns
            cp $DATA_DIR/$tensor.head $DATA_DIR/$tensor.stns
            cat $DATA_DIR/$tensor.tns >> $DATA_DIR/$tensor.stns
            TENSOR_DEP=`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/sparten/build",RES_DIR="$RES_DIR" ./batch_scripts/sparten.apr.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
            sbatch -d afterany:${TENSOR_DEP} --export TENS_PATH="${DATA_DIR}/${tensor}" ./batch_scripts/remove_stns.sh
        else
            TENSOR_DEP=`sbatch --export TENS="$tensor",TENSORDIR="$DATA_DIR",RUN_DIR="$ROOT_DIR/sparten/build",RES_DIR="$RES_DIR" ./batch_scripts/sparten.apr.${ARCH}.sh | grep "^Submitted" | cut -f 4 -d ' '`
        fi
        DEPENDENCIES=${DEPENDENCIES}:${TENSOR_DEP}
    fi
done
sbatch -d afterany${DEPENDENCIES} --export LOGFILE_MATCH="sparten.apr.${ARCH}.${CORES}.*.output",RES_DIR="$RES_DIR",FILE="$RES_DIR/sparten.apr.${ARCH}.${CORES}.csv" ./batch_scripts/cleanup.sh


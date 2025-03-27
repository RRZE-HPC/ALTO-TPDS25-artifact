#!/bin/bash -l

#SBATCH -J remove_stns
#SBATCH -N 1
#SBATCH -t 00:10:00
#SBATCH --output=%x.%j.output
#SBATCH --export=NONE

unset SLURM_EXPORT_ENV

if [ -z "$TENS_PATH" ]; then
    echo -e "No tensor name given."
    exit 1
fi

rm $TENS_PATH.stns

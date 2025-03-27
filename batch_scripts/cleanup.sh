#!/bin/bash -l

#SBATCH -J cleanup
#SBATCH -N 1
#SBATCH -t 00:10:00
#SBATCH --output=%x.%j.output
#SBATCH --export=NONE

unset SLURM_EXPORT_ENV

if [ -z "$FILE" ]; then
    echo -e "No file for cleanup given."
    exit 1
fi
if [ -z "$LOGFILE_MATCH" ]; then
    echo -e "No logfiles given."
    exit 1
fi
if [ -z "$RES_DIR" ]; then
    echo -e "No result directory given."
    exit 1
fi

TMPFILE="$FILE.tmp"
HEADER=`head -n 1 $FILE`
HEADER_ESC="$(printf '%s' "$HEADER" | sed -e 's/[]\/$*.^|[]/\\&/g' | sed ':a;N;$!ba;s,\n,\\n,g')"
sed "/$HEADER_ESC/d" $FILE > $TMPFILE
echo $HEADER > $FILE
sort -t "," -k 1,1 $TMPFILE >> $FILE
rm $TMPFILE
cd $RES_DIR/..
mv ${LOGFILE_MATCH} $RES_DIR/

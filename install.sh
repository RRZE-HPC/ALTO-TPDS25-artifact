#!/usr/bin/bash

CUR_DIR=`pwd`
ROOT_DIR=`pwd`/..

# --------- Build software ---------
export CXX=`which icpc`
export CC=`which icc`
## Build ALTO
cd $ROOT_DIR/ALTO
make distclean
# Make for mttkrp64
make
mv cpd64 cpd64-fp
# Make for mttkrp128
sed -i "s/ALTO_MASK_LENGTH = 64/ALTO_MASK_LENGTH = 128/g" config.mk
make clean
make
mv cpd128 cpd128-fp
## APR OTF
# Make for cp-apr128 w/ likwid
sed -i "s/ENABLE_LIKWID ?= false/ENABLE_LIKWID ?= true/g" config.mk
sed -i "s/ALTO_VAL_TYPE = FP_TYPE/ALTO_VAL_TYPE = INT32/g" config.mk
make clean
make
mv cpd128 cpd128-i32otf
# Make for cp-apr64 w/ likwid
sed -i "s/ALTO_MASK_LENGTH = 128/ALTO_MASK_LENGTH = 64/g" config.mk
make clean
make
mv cpd64 cpd64-i32otf
## APR PRE
sed -i "s/#define OTF/\/\/#define OTF/g" include/apr.hpp
sed -i "s/\/\/#define PRE/#define PRE/g" include/apr.hpp
make clean
make
mv cpd64 cpd64-i32pre
sed -i "s/ALTO_MASK_LENGTH = 64/ALTO_MASK_LENGTH = 128/g" config.mk
make clean
make
mv cpd128 cpd128-i32pre

## Build ParTI
cd $ROOT_DIR/ParTI
./build.sh

## Build SPLATT
cd $ROOT_DIR/splatt
./configure --intel --build-dir=./build/intel
make -j

## Build STeF
cd $ROOT_DIR/STeF
make

## Build SparTen
cd $ROOT_DIR/sparten
mkdir -p build/openmp
cd build/openmp
cmake -DKokkos_ENABLE_OPENMP=ON -DKokkos_ARCH_NATIVE=1 ../../sparten/
make -j

cd $CUR_DIR
echo "Done."

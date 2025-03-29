#!/usr/bin/bash

CUR_DIR=`pwd`
ROOT_DIR=`pwd`/..

# --------- Download software ---------
## Download ALTO
cd $ROOT_DIR
if [ ! -d "ALTO" ]; then
    git clone https://github.com/IntelLabs/ALTO.git
fi
cd ALTO
git checkout -b tmp a8396c6
# Apply patch
cp $ROOT_DIR/artifact/patches/alto_patch.diff ./
cp $ROOT_DIR/artifact/patches/likwid-marker.h include/
cp $ROOT_DIR/artifact/patches/include_LIKWID.mk mk/
git apply alto_patch.diff

## Download ParTI
cd $ROOT_DIR
git clone https://github.com/hpcgarage/ParTI.git
cd ParTI
git checkout -b tmp a520a5a
# Apply patch
cp $ROOT_DIR/artifact/patches/parti_patch.diff ./
git apply parti_patch.diff

## Download SPLATT
cd $ROOT_DIR
git clone https://github.com/ShadenSmith/splatt.git
cd splatt
git checkout -b tmp 6cb8628
# Apply patch
cp $ROOT_DIR/artifact/patches/splatt_patch.diff ./
git apply splatt_patch.diff

## Download STeF
cd $ROOT_DIR
git clone https://github.com/HPCRL/STeF.git
cd STeF
git checkout -b tmp 6a4899f
cp $ROOT_DIR/artifact/patches/stef_patch.diff ./
git apply stef_patch.diff

## Download SparTen
cd $ROOT_DIR
mkdir sparten
cd sparten
git clone https://github.com/sandialabs/sparten.git
cd sparten
git checkout -b tmp fc2b661
cp $ROOT_DIR/artifact/patches/sparten_patch.diff ./
git apply sparten_patch.diff
git submodule update --init --recursive

# --------- Download datasets ---------
cd $ROOT_DIR
mkdir data
cd data
## FROSTT (see http://frostt.io/)
# LBNL
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/lbnl-network/lbnl-network.tns.gz
gzip -d lbnl-network.tns
mv lbnl-network.tns lbnl.tns
# NIPS
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/nips/nips.tns.gz
gzip -d nips.tns.gz
# UBER
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/uber-pickups/uber.tns.gz
gzip -d uber.tns.gz
# CHICAGO
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/chicago-crime/comm/chicago-crime-comm.tns.gz
gzip -d chicago-crime-comm.tns.gz
mv chicago-crime-comm.tns chicago.tns
# VAST
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/vast-2015-mc1/vast-2015-mc1-5d.tns.gz
gzip -d vast-2015-mc1-5d.tns.gz
mv vast-2015-mc1-5d.tns vast.tns
# ENRON
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/enron/enron.tns.gz
gzip -d enron.tns.gz
# NELL-2
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/nell/nell-2.tns.gz
gzip -d nell-2.tns.gz
# FLICKR
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/flickr/flickr-4d.tns.gz
gzip -d flickr-4d.tns.gz
# DELI
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/delicious/delicious-4d.tns.gz
gzip -d delicious-4d.tns.gz
# NELL-1
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/nell/nell-1.tns.gz
gzip -d nell-1.tns.gz
# AMAZON
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/amazon/amazon-reviews.tns.gz
gzip -d amazon-reviews.tns.gz
mv amazon-reviews.tns amazon.tns
# PATENTS
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/patents/patents.tns.gz
gzip -d patents.tns.gz
# REDDIT
wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/reddit-2015/reddit-2015.tns.gz
gzip -d reddit-2015.tns.gz
mv reddit-2015.tns reddit.tns

## HaTen2 (see https://datalab.snu.ac.kr/haten2/) not available -> download from FROSTT
## DARPA
#wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/1998DARPA/1998DARPA.tns.gz
#gzip -d 1998DARPA.tns.gz
#mv 1998DARPA.tns darpa.tns
## FB-M
#wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/freebase_music/freebase_music.tns.gz
#gzip -d freebase_music.tns.gz
#mv freebase_music.tns fb-m.tns
## LANL-2
#wget https://s3.us-east-2.amazonaws.com/frostt/frostt_data/LANL2_netflow/LANL2_netflow.tns.gz
#gzip -d LANL2_netflow.tns.gz
#mv LANL2_netflow.tns lanl2.tns

## Remove archives
rm *gz

## Copy headers
cp $ROOT_DIR/artifact/data/*head ./

cd $CUR_DIR
echo "Done."

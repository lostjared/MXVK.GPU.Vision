#!/bin/sh

git clone https://github.com/lostjared/libmx2.git
cd libmx2/libmx
mkdir build && cd build
cmake .. -DEXAMPLES=OFF -DOPENGL=ON
make -j$(nproc)
sudo make install
cd ../../../
git clone https://github.com/lostjared/MXVK.GPU.Vision.git
cd MXVK.GPU.Vision/MXWrite
mkdir build1 && cd build1
cmake .. && make -j$(nproc) && sudo make install
cd ../..
cd acidcam-gpu
mkdir build && cd build
cmake .. 
make -j$(nproc) && sudo make install
cd ../../
cd ACMX2
mkdir build && cd build
cmake .. -DAUDIO=ON
make -j$(nproc) && sudo make install
cd ../../
cmake -S MXVK.GPU.Vision/interface -B build/interface -DCMAKE_BUILD_TYPE=Release
cmake --build build/interface --parallel "$(nproc)" && sudo cmake --install build/interface
echo "Launch mxvk-gui and select the ACMX2 OpenGL backend."

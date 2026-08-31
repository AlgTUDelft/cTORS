FROM ubuntu:24.04 AS base

# docker build -t tors-base .
# docker run --network="host" --rm -it tors-base /bin/bash

ENV DEBIAN_FRONTEND noninteractive

RUN apt-get clean && apt-get update && apt-get install -y locales
RUN echo "en_US.UTF-8 UTF-8" > /etc/locale.gen && \
    locale-gen
ENV LC_ALL en_US.UTF-8
ENV LANG en_US.UTF-8
ENV LANGUAGE en_US.UTF-8
ENV SHELL /bin/bash

# switch to bash within the container so ROS sourcing is easy in build commands
SHELL ["/bin/bash", "-c"]

# Install build toolchain, git (needed for CMake FetchContent of pybind11/doctest),
# and protobuf via apt instead of building it from source: this pulls in only the
# C++ runtime/compiler we need (not every language binding) and is much faster
# than a from-source ./configure && make build.
RUN apt-get update && \
    apt-get install -y \
        build-essential \
        ca-certificates \
        cmake \
        git \
        libprotobuf-dev \
        protobuf-compiler \
        python3-dev \
        python3-pip && \
    apt-get clean

FROM base as build_ctors
# Copy files needed for build -- this is a bit rough, but works for now
# This way, changes to the files in the agent, and episode files in the
# TORS directory and the json in the data directory don't trigger a rebuild
RUN mkdir /ctors
COPY . /ctors
COPY TORS/requirements /ctors/TORS/requirements
COPY TORS/requirements-visualizer /ctors/TORS/requirements-visualizer
COPY cTORS /ctors/cTORS
COPY cTORSTest /ctors/cTORSTest
COPY protos /ctors/protos
COPY pyTORS /ctors/pyTORS
COPY setup.py /ctors/
COPY CMakeLists.txt /ctors/
WORKDIR /ctors


#install requirements
# --break-system-packages: Ubuntu 24.04's python3-pip refuses system-wide installs
# (PEP 668) by default; this is a container image with no other consumer of the
# system python, so that protection isn't needed here.
RUN python3 -m pip install --break-system-packages -r TORS/requirements
#RUN python3 -m pip install --break-system-packages -r TORS/requirements-gym --no-cache-dir #--no-cache-dir to prevent out of memory errors
RUN python3 -m pip install --break-system-packages -r TORS/requirements-visualizer


#Build cTORS
RUN mkdir agents && \
    mkdir TORS/log_tensorboard && \
    mkdir build
RUN python3 setup.py install

# Copy all of the json files in now that the build has completed. Changes to the json files
# (which might occur more often) will only trigger the subsequent commands to run and not
# the entire CMake build for cTORS.
COPY . /ctors

#Configure visualizer
WORKDIR /ctors/TORS/visualizer
ENV FLASK_APP main.py
ENV FLASK_ENV development
ENV FLASK_RUN_PORT=5005

WORKDIR /ctors

#Run run.py
#WORKDIR /ctors/TORS
#RUN python3 run.py

#Run run_gym.py
#WORKDIR /ctors/TORS
#RUN python3 run_gym.py

#Run visualizer
#WORKDIR /ctors/TORS/visualizer
#RUN python3 -m flask run

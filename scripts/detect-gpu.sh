#!/bin/bash

if command -v nvidia-smi &> /dev/null
then
    echo "gpu"
else
    echo "cpu"
fi

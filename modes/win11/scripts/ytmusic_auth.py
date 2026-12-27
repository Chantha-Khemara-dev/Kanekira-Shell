#!/usr/bin/env python3
# Compatibility shim only: the external inir-accel binary spawns
# `python3 $INIR_YTMUSIC_AUTH ...`, so this filename must stay valid Python.
# All logic lives in the Rust binary next to this file (ytmusic_auth);
# the original Python core is kept as ytmusic_auth.py.bak.
import os
import sys

_bin = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ytmusic_auth")
os.execv(_bin, [_bin] + sys.argv[1:])

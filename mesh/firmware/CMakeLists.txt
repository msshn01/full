# Acil Durum LoRa Mesh — kart yazılımı (LILYGO T3 V1.6.1: ESP32 + SX1278 433 MHz)
# Derleme:  . ~/.espressif/tools/activate_idf_v6.1.sh && idf.py build
cmake_minimum_required(VERSION 3.22)

include($ENV{IDF_PATH}/tools/cmake/project.cmake)
# Sadece gerçekten kullanılan bileşenler derlensin (derleme hızlı olsun)
idf_build_set_property(MINIMAL_BUILD ON)
project(acil_mesh)

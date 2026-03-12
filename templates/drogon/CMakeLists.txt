cmake_minimum_required(VERSION 3.16)

project(systrix_drogon)

find_package(Drogon CONFIG REQUIRED)

add_executable(app main.cc)

target_link_libraries(app Drogon::Drogon)

@echo off
rem Starts the test copy with its own settings folder. It never uses the settings of installed copies.
set "HERE=%~dp0"
set "RUSTYFILES_CONFIG_DIR=%HERE%data\rusty"
set "RUSTYFILES_MULTI_INSTANCE=1"
set "ARGUS_TEST_DATA_ROOT=%HERE%data\argus"
set "QAMRA_TASK_MANAGER=%HERE%argus.exe"
set "QAMRA_TASK_MANAGER_ARGS=--test --identifier dev.argus.taskmanager.test.qamra"
start "" "%HERE%rustyfiles.exe" %*

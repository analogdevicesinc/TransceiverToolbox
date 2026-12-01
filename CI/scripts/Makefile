# Usage:
#	make <target> MLRELEASE=<MATLAB release version ex: R2018b> HDLBRANCH=<HDL git branch ex: hdl_2018_r1>
# Example
#	make build MLRELEASE=R2025b HDLBRANCH=hdl_2026_r1

SHELL := /bin/bash

MLFLAGS := -nodisplay -nodesktop -nosplash

ifeq ($(MLRELEASE),)
MLRELEASE := R2025b
endif

ifeq ($(HDLBRANCH),)
HDLBRANCH := hdl_2026_r1
endif

ifeq ($(OS),Windows_NT)
MLPATH := /cygdrive/c/Program\ Files/MATLAB
MLFLAGS := $(MLFLAGS) -wait
else
UNAME_S := $(shell uname -s)
ifeq ($(UNAME_S),Linux)
MLPATH := /opt/MATLAB
endif
ifeq ($(UNAME_S),Darwin)
MLPATH := /Applications
MLRELEASE := MATLAB_${MLRELEASE}.app
endif
endif

ifeq ($(BOARD),)
BOARD :=
endif

ifeq ($(INCLUDE_EXAMPLES),)
INCLUDE_EXAMPLES := 1
endif

GITTAG := $(shell git describe --tags HEAD)

.ONESHELL:
build:
	# Uses the HDLBRANCH variable
	bash build_bsp.sh

add_libad9361:
	cd ../.. ; \
	mkdir deps ; \
	cd deps ; \
	mkdir linux ; \
	cd linux ; \
	wget http://swdownloads.analog.com/cse/travis_builds/master_latest_libad9361-iio-trusty.tar.gz ; \
	tar xvf *.tar.gz ; \
	mv usr/local/lib/* . ; \
	mv usr/local/include ../ ; \
	rm -rf usr ; \
	rm *.tar.gz ; \
	cd .. ; \
	mkdir osx ; \
	cd osx ; \
	wget http://swdownloads.analog.com/cse/travis_builds/master_latest_libad9361-iio-osx_10.12.tar.gz ; \
	tar xvf *.tar.gz ; \
	cd ad9361* ; \
	mv usr/local/lib/ad9361.framework/Versions/Current/ad9361 ../libad9361.dylib ; \
	cd .. ; \
	rm -rf ad9361-*-Darwin ; \
	rm *.tar.gz ; \
	cd .. ; \
	mkdir win ; \
	cd win ; \
	wget "https://github.com/analogdevicesinc/libad9361-iio/releases/download/v0.2/libad9361-0.2-win64.zip" -O lib.zip ; \
	unzip lib.zip ; \
	mv libad9361-win64/* . ; \
	rm -rf libad9361-win64 ; \
	rm *.h ; \
	rm lib.zip

test_installer:
	cd ../.. ; \
	cp *.mltbx test/ ; \
	if [ -d hdl ]; then \
		cp hdl/vendor/AnalogDevices/hdlcoder_board_customization.m test/hdlcoder_board_customization_local.m ; \
		sed -i "s/hdlcoder_board_customization/hdlcoder_board_customization_local/g" test/hdlcoder_board_customization_local.m ; \
	fi ; \
	bash $(CURDIR)/run_matlab_ci.sh ${MLPATH}/$(MLRELEASE)/bin/matlab -batch "cd('test');runInstallerTests('$(BOARD)');"

test:
	cd ../.. ; \
	echo "test: $$(ldd --version 2>&1 | head -n1); $$(. /etc/os-release && echo $$PRETTY_NAME)" ; \
	echo "test: libudev: $$(ls -1 /lib/x86_64-linux-gnu/libudev.so* 2>/dev/null | tr '\n' ' ')" ; \
	echo "test: udev libs bundled with Vivado: $$(find /opt/Xilinx/*/Vivado/lib -name 'libudev*' 2>/dev/null | tr '\n' ' ')" ; \
	# Vivado 2025.x child processes (launch_runs) abort with "realloc(): invalid
	# pointer/old size" in containers unless the system libudev is preloaded.
	if [ -e /lib/x86_64-linux-gnu/libudev.so.1 ]; then \
		export LD_PRELOAD="/lib/x86_64-linux-gnu/libudev.so.1$${LD_PRELOAD:+ $$LD_PRELOAD}" ; \
		echo "test: LD_PRELOAD=$$LD_PRELOAD" ; \
	fi ; \
	bash $(CURDIR)/run_matlab_ci.sh ${MLPATH}/$(MLRELEASE)/bin/matlab -batch "cd('test');runTests('$(BOARD)');" ; \
	EC=$$? ; \
	for f in $$(find test -name 'hs_err_pid*.log' 2>/dev/null); do \
		echo "===== Vivado crash log: $$f" ; head -n 200 "$$f" ; \
	done ; \
	exit $$EC

test_streaming:
	cd ../.. ; \
	${MLPATH}/$(MLRELEASE)/bin/matlab $(MLFLAGS) -r "addpath(genpath('test'));addpath(genpath('deps'));runHWTests;"

run_NonHWTests:
	cd ../.. ; \
        ${MLPATH}/$(MLRELEASE)/bin/matlab $(MLFLAGS) -r "addpath(genpath('test'));runNonHWTest;"

test_evm:
	cd ../.. ; \
	${MLPATH}/$(MLRELEASE)/bin/matlab $(MLFLAGS) -r "addpath(genpath('test'));addpath(genpath('deps'));hwTestRunner;"

test_modem:
	cd ../.. ; \
	${MLPATH}/$(MLRELEASE)/bin/matlab $(MLFLAGS) -r "addpath(genpath('hdl'));cd('targeting');addpath(genpath('modem-qpsk'))"

test_synth:
	bash synth_designs.sh $(BOARD)

test_targeting_demos:
	bash targeting_designs.sh

lte_pa_app:
	cd ../../trx_examples/streaming/LTE_PA_App/ ; \
	${MLPATH}/$(MLRELEASE)/bin/matlab -batch "genLTEPAInstaller"

gen_tlbx:
	@# Subshell: this Makefile uses .ONESHELL, so a bare cd would leak into
	@# the MATLAB command below, which must run from CI/scripts.
	( cd ../.. && \
	  echo "gen_tlbx: packaged folder sizes:" && \
	  du -sh doc trx_examples hdl deps 2>/dev/null ; \
	  echo "gen_tlbx: file counts:" ; \
	  for d in doc trx_examples hdl deps; do [ -d "$$d" ] && echo "  $$d: $$(find "$$d" -type f | wc -l) files"; done ; true )
	START=$$(date +%s) ; \
	ML_TIMEOUT=1200 bash $(CURDIR)/run_matlab_ci.sh ${MLPATH}/$(MLRELEASE)/bin/matlab -batch "genTlbx($(INCLUDE_EXAMPLES))" ; \
	EC=$$? ; echo "gen_tlbx: MATLAB finished in $$(( $$(date +%s) - START ))s (exit $$EC)" ; exit $$EC

linter:
	${MLPATH}/$(MLRELEASE)/bin/matlab $(MLFLAGS) -r "linter;exit();"

doc:
	${MLPATH}/$(MLRELEASE)/bin/matlab $(MLFLAGS) -r "cd('../doc');genhtml();exit();"

zip:
	cd ../.. ; \
	mkdir zip ; \
	zip -r zip/AnalogDevicesBSP_$(GITTAG).zip deps doc hdl hil_models targeting info.xml LICENSE README.md test/*.log

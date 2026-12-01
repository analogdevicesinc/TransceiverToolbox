@Library('tfc-lib@adef-ci') _

dockerConfig = getDockerConfig(['MATLAB','Vivado','Internal'], matlabHSPro=false)
dockerConfig.add("-e MLRELEASE=R2025b")
dockerHost = 'docker'

// Read the commit message on a regular agent and pass it to gitParseFlags.
// Without an argument, gitParseFlags checks out on node('master'), and the
// shared controller executors can keep a build queued for hours.
def commitMessage = ''
node(dockerHost) {
    checkout scm
    commitMessage = sh(script: 'git log -1 --pretty=%B', returnStdout: true).trim()
    cleanWs()
}
flags = gitParseFlags(commitMessage)

// HDL Tests image: Ubuntu 22.04, built on each agent from the ToolboxCommon
// submodule's Dockerfile, so no registry is required; Docker layer caching
// makes rebuilds fast. The other stages stay on tfcollins/hdl-ci.
//
// Note: the Vivado 2025.1 "realloc(): invalid pointer" crashes seen at
// launch_runs happen in both images; they are fixed by the libudev preload in
// CI/scripts/run_matlab_ci.sh, not by this image. The slow gen_tlbx runs seen
// earlier were caused by stale workspace files, fixed by the git clean below.
hdlImageName = 'adi/hdl-ci:ubuntu22.04'
hdlImageContext = '+adi/+common/ci/docker/hdl-ci'

// Same as dockerParallelBuild from tfc-lib, but runs in hdlImageName.
def hdlDockerParallelBuild(branchNames, nodeLabel, dockerArgs, dockerstages) {
    def tests = [:]
    if (dockerArgs instanceof List) {
        dockerArgs = dockerArgs.join(' ')
    }
    for (int j = 0; j < branchNames.size(); j++) {
        def bn = branchNames[j]
        def branchName = (bn instanceof String) ? bn : bn.join('_')
        tests[branchName] = {
            node(label: nodeLabel) {
                stage(branchName) {
                    checkout scm
                    // Remove leftovers (partial .mltbx, bsp.prj, test/tp* Vivado projects)
                    // from aborted runs; checkout scm keeps untracked files.
                    sh 'git clean -ffdx && git submodule foreach --recursive git clean -ffdx'
                    sh 'git submodule update --init "+adi/+common"'
                    def img = docker.build(hdlImageName, hdlImageContext)
                    img.inside(dockerArgs) {
                        println "Running on ${env.NODE_NAME}"
                        dockerstages(bn)
                    }
                    cleanWs()
                }
            }
        }
    }
    parallel tests
}

////////////////////////////

hdlBranches = ['main','hdl_2026_r1']

stage("Build Toolbox") {
    dockerParallelBuild(hdlBranches, dockerHost, dockerConfig) { 
	branchName ->
	try {
		withEnv(['HDLBRANCH='+branchName,'LC_ALL=C.UTF-8','LANG=C.UTF-8']) {
		    checkout scm
		    // Remove leftovers (partial .mltbx, bsp.prj, test/tp* Vivado projects)
		    // from aborted runs; checkout scm keeps untracked files.
		    sh 'git clean -ffdx && git submodule foreach --recursive git clean -ffdx'
		    sh 'git submodule update --init' 
		    sh 'make -C ./CI/scripts build'
		    // sh 'pip3 install -r requirements_doc.txt'
		    // sh 'make -C ./CI/gen_doc doc_ml'
		    sh 'make -C ./CI/scripts add_libad9361'
		    sh 'make -C ./CI/scripts gen_tlbx'
		}
        } catch(Exception ex) {
		if (branchName == 'hdl_2026_r1') {
		    error('Production Toolbox Build Failed')
		}
		else {
		    unstable('Development Build Failed')
		}
        }
        if (branchName == 'hdl_2026_r1') {
            local_stash('builtSources')
            archiveArtifacts artifacts: 'hdl/*', followSymlinks: false, allowEmptyArchive: true
        }
    }
}

/////////////////////////////////////////////////////

boardNames = [
    'fmcomms2_zed',
    'fmcomms2_zc702','fmcomms5_zc702',
    'fmcomms2_zc706','fmcomms5_zc706','adrv9371x_zc706','adrv9009_zc706',
    'fmcomms2_zcu102','adrv9002_zcu102','adrv9009_zcu102','adrv9009zu11eg_adrv2crr_fmc','adrv9371x_zcu102','fmcomms8_zcu102',
    'adrv9361z7035_ccbob_cmos','adrv9361z7035_ccbob_lvds','adrv9361z7035_ccfmc_lvds',
    'adrv9364z7020_ccbob_cmos','adrv9364z7020_ccbob_lvds',
    'pluto']
dockerConfig.add("-e HDLBRANCH=hdl_2026_r1")

cstage("HDL Tests", "", flags) {
    hdlDockerParallelBuild(boardNames, dockerHost, dockerConfig) { 
        branchName ->
        withEnv(['BOARD='+branchName]) {
            cstage("Source", branchName, flags) {
                local_unstash('builtSources')
                sh 'make -C ./CI/scripts test'
                junit testResults: 'test/*.xml', allowEmptyResults: true
                archiveArtifacts artifacts: 'test/logs/*', followSymlinks: false, allowEmptyArchive: true
            }
/*
            stage("Synth") {
                unstash "builtSources"
                sh 'make -C ./CI/scripts test_synth'
                junit testResults: 'test/*.xml', allowEmptyResults: true
                archiveArtifacts artifacts: 'test/logs/*', followSymlinks: false, allowEmptyArchive: true
            }
*/
            cstage("Installer", branchName, flags) {
                local_unstash('builtSources')
                sh 'rm -rf hdl'
                sh 'make -C ./CI/scripts test_installer'
                junit testResults: 'test/*.xml', allowEmptyResults: true
                archiveArtifacts artifacts: 'test/logs/*', followSymlinks: false, allowEmptyArchive: true
            }
        }
    }
}

/////////////////////////////////////////////////////

demoNames = ['HDLFrequencyHopper','HDLTuneAGC','KernelFrequencyHopper']

def deployments = [:]
for (int i=0; i < demoNames.size(); i++) {
    def demo = demoNames[i];
    def nodeLabel = 'baremetal';
    if (demo.contains("zcu102"))
        nodeLabel = 'baremetal && high_memory';
    deployments[demo] = { node(nodeLabel) {
        stage("Demo Tests") {
            withEnv(['DEMO='+demo,'MLRELEASE=R2025b','HDLBRANCH=hdl_2026_r1','LC_ALL=C.UTF-8','LANG=C.UTF-8']) {
                try {
                    stage(demo) {
                        echo "Node: ${env.NODE_NAME}"
                        echo "Demo: ${env.DEMO}"
                        local_unstash('builtSources', '', false)
                        sh 'make -C ./CI/scripts test_targeting_demos'
                        junit testResults: 'test/*.xml', allowEmptyResults: true
                        archiveArtifacts artifacts: 'test/*', followSymlinks: false, allowEmptyArchive: true
                    }
                }
                finally {
                    cleanWs();
                }
            }
        }
    }}
}

parallel deployments

/////////////////////////////////////////////////////

node('baremetal') {
	stage("NonHW Tests") {
        stage("NonHW") {
            local_unstash('builtSources', '', false)
            sh 'make -C ./CI/scripts run_NonHWTests'
        }
    }
}

/////////////////////////////////////////////////////

appNames = ['lte_pa_app']

cstage("Build Deployable Apps", "", flags) {
    dockerParallelBuild(appNames, dockerHost, dockerConfig) { 
        branchName ->
        withEnv(['APP='+branchName]) {
            cstage("Build DApps", branchName, flags) {
                local_unstash('builtSources')
                sh 'make -C ./CI/scripts ${APP}'
                archiveArtifacts artifacts: 'trx_examples/streaming/LTE_PA_App/LTEPAinstaller/*.exe', followSymlinks: false, allowEmptyArchive: true
                archiveArtifacts artifacts: 'trx_examples/streaming/LTE_PA_App/LTEPAinstaller/*.install', followSymlinks: false, allowEmptyArchive: true
            }
        }
    }
}

/////////////////////////////////////////////////////

classNames = ['AD9361','AD9363','AD9364','AD9371','ADRV9009']

cstage("Hardware Streaming Tests", "", flags) {
    dockerParallelBuild(classNames, dockerHost, dockerConfig) { 
        branchName ->
        withEnv(['HW='+branchName]) {
            local_unstash("builtSources")
            sh 'echo ${HW}'
            // sh 'make -C ./CI/scripts test_streaming'
        }
    }
}

//////////////////////////////////////////////////////

node('baremetal || lab_b5') {
    cstage('Deploy Development', "", flags) {
        local_unstash("builtSources", '', false)
        uploadArtifactory('TransceiverToolbox','*.mltbx')
    }
}


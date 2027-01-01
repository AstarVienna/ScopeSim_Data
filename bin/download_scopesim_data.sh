#!/usr/bin/env bash

# https://betterdev.blog/minimal-safe-bash-script-template/
set -Eeuo pipefail



# Setup temporary directory. https://stackoverflow.com/a/34676160/2097

# The temp directory used.
DIR_WORK=$(mktemp -d)

# check if tmp dir was created
if [[ ! "${DIR_WORK}" || ! -d "${DIR_WORK}" ]]; then
  echo "Could not create temp dir"
  exit 1
fi

# deletes the temp directory
function cleanup {
  rm -r "${DIR_WORK}"
  echo "Deleted temp working directory ${DIR_WORK}"
}

# register the cleanup function to be called on the EXIT signal
trap cleanup EXIT


if [[ $# -gt 1 ]]; then
  echo "Usage: $0 [data directory]"
  exit 2
fi

if [[ $# -lt 2 ]]; then
  DIR_DATA=$(python -c "from scopesim_data import cache_dir; print(cache_dir)")
  # DIR_DATA_SKYCALC=$(python -c "from scopesim_data import dir_cache_skycalc; print(dir_cache_skycalc)")
else
  DIR_DATA=$1
  # DIR_DATA_SKYCALC="${DIR_DATA}/skycalc_ipy"
fi


# Get the right directories.
mkdir -p "${DIR_WORK}"
mkdir -p "${DIR_DATA}"
# mkdir -p "${DIR_DATA_SKYCALC}"

# export SKYCALC_IPY_CACHE_DIR="${DIR_DATA_SKYCALC}"
export SCOPESIM_DATA_CI_FLAG=1

# Create the environment.
python -m venv envdata
source envdata/bin/activate
pip install -e .
pushd "${DIR_WORK}"

# Download and install all the packages. Has to be done from git, because the
# releases do not (always) have the test files.
# All poetry files are updated with `poetry update` to ensure we test the latest
# versions of our dependencies.

git clone https://github.com/AstarVienna/astar-utils.git
git clone https://github.com/AstarVienna/Pyckles.git
git clone https://github.com/AstarVienna/speXtra.git
git clone https://github.com/AstarVienna/ScopeSim.git
git clone https://github.com/AstarVienna/skycalc_ipy.git
git clone https://github.com/AstarVienna/AnisoCADO.git
git clone https://github.com/AstarVienna/ScopeSim_Templates.git
git clone https://github.com/AstarVienna/scopesim-targets.git
git clone https://github.com/AstarVienna/irdb.git

# These need to be in descending order (dependents before their dependencies)
# to avoid overwriting a dev install with a released version. In particular,
# scopesim-targets must come before ScopeSim and speXtra, and astar-utils must
# come last, because almost everything else depends on it.
pushd irdb
# irdb doesn't use poetry yet
pip install -r requirements.github_actions.txt
popd

pip install -e scopesim-targets
pip install -e ScopeSim_Templates
pip install -e ScopeSim
pip install -e speXtra
pip install -e skycalc_ipy
pip install -e Pyckles
pip install -e AnisoCADO
pip install -e astar-utils


# Run the tests.
pushd astar-utils
python -m pytest
popd

pushd Pyckles
python -m pytest
popd

pushd speXtra
python -m pytest
popd

pushd skycalc_ipy
python -m pytest
popd

pushd AnisoCADO
python -m pytest
popd

pushd ScopeSim_Templates
python -m pytest
popd

pushd ScopeSim
python -m pytest
bash ./runnotebooks.sh
popd

pushd scopesim-targets
python -m pytest
# The notebooks find the irdb via link_irdb(), i.e. next to the ScopeSim clone.
python -m pytest docs --notebooks
popd

pushd irdb
python -m pytest
# TODO: Refactor running IRDB notebooks into separate file.
for fn in METIS/docs/example_notebooks/*.ipynb; do echo "${fn}"; /usr/bin/time -v jupytext --execute --update "${fn}"; done
pytest METIS/docs/example_notebooks/demos --notebooks
sed -i "s/USE_FULL_DETECTOR = True/USE_FULL_DETECTOR = False/g" MICADO/docs/example_notebooks/*.ipynb
sed -i 's/# cmd\[\\"!SIM.spectral.spectral_bin_width/cmd\[\\"!SIM.spectral.spectral_bin_width/g' MICADO/docs/example_notebooks/*.ipynb
for fn in MICADO/docs/example_notebooks/*.ipynb; do echo "${fn}"; /usr/bin/time -v jupytext --execute --update "${fn}"; done
popd


# Leave DIR_WORK
popd

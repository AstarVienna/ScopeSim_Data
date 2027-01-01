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
  # Need -f because git objects are write-protected, so rm would ask for each.
  rm -rf "${DIR_WORK}"
  echo "Deleted temp working directory ${DIR_WORK}"
}

# register the cleanup function to be called on the EXIT signal
trap cleanup EXIT


# Make astar-utils (and thus skycalc_ipy and speXtra) store any downloads in the
# data directory of the scopesim_data package, which is installed in editable
# mode below, so new files end up in this repository.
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

git clone https://github.com/AstarVienna/Pyckles.git
git clone https://github.com/AstarVienna/speXtra.git
git clone https://github.com/AstarVienna/ScopeSim.git
git clone https://github.com/AstarVienna/skycalc_ipy.git
git clone https://github.com/AstarVienna/AnisoCADO.git
git clone https://github.com/AstarVienna/ScopeSim_Templates.git
git clone https://github.com/AstarVienna/irdb.git

# These need to be in descending order to avoid overwriting
# a dev install with a released version.
pushd irdb
# irdb doesn't use poetry yet
pip install -r requirements.github_actions.txt
popd

pip install -e ScopeSim_Templates
pip install -e ScopeSim
pip install -e speXtra
pip install -e skycalc_ipy
pip install -e Pyckles
pip install -e AnisoCADO


# Run the tests.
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

#!/usr/bin/env -S bash -e

WORKDIR=`dirname "$0"`
cd "$WORKDIR"

# Create separate virtualenv for documentation build to avoid conflicts with dev env
if [ -d env-docs ]; then
    echo "Removing existing env-docs..."
    rm -rf env-docs
fi

echo "Creating documentation virtualenv..."
python3 -m venv env-docs
. env-docs/bin/activate

echo "Installing documentation dependencies..."
pip install --upgrade pip --quiet
pip install -r requirements.docs.txt

echo "Building HTML documentation..."
cd docs
make html
cd ..

echo "Installing documentation to static directory..."
rm -rf ./bounca/static/docs/* || true
cp -r ./docs/build/html/ ./bounca/static/docs/

echo "Documentation built successfully in ./bounca/static/docs/"
echo "Note: env-docs virtualenv left in place for incremental rebuilds"

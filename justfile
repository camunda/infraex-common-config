# this file is a recipe file for the project

# Install the tools pinned in .tool-versions, without asdf (see tooling/README.md)
install-tooling:
    tooling/install-tools.sh

# Run the tool installer tests
test-tooling:
    tooling/test.sh

# Run the Azure resource group sweep against a stubbed CLI
test-azure-cleanup:
    ./.github/workflows/scripts/tests/azure_rg_cleanup_test.sh

# Run the S3 part of the weekly AWS global cleanup against a stubbed CLI
test-aws-global-cleanup:
    ./.github/workflows/scripts/tests/aws_global_cleanup_test.sh

# Check that every Renovate version annotation in this repository extracts one dependency
check-renovate-annotations:
    ./.github/workflows/scripts/check_renovate_annotations.py --preset default.json5 --root .

# Run the Renovate annotation checker against its own fixtures
test-renovate-annotations:
    ./.github/workflows/scripts/tests/check_renovate_annotations_test.sh

# Run the Renovate lookup checker against its own fixtures
test-renovate-lookup:
    ./.github/workflows/scripts/tests/check_renovate_lookup_test.sh

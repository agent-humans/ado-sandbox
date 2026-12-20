# Supply real fully built pipelines

Real fully built pipelines for `examples/pipelines/`, with secrets removed, each with its expected result recorded from a real ADO run (`docs/architecture.md` §11 step 1, decision [0061](../decisions/0061-acceptance-pipelines-and-expected-results.md)). They no longer block the fixtures spec: `synthetic-azure-bash` counts as one acceptance pipeline, and real ones are added as the owner supplies them.

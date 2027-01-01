// Environment.ExitCode belongs to the whole test process, so two worker tests must never run at the same time.
[assembly: CollectionBehavior(DisableTestParallelization = true)]

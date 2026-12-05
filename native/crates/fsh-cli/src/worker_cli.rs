use crate::{Failure, Outcome};

/// `formshot-engine worker [--bind ADDR] [--port N] [--name NAME] [--slots N] [--threads N] [--device cpu|gpu|auto] [--cache DIR] [--once]`.
pub(crate) fn run(args: &[String]) -> Outcome {
    let _ = args;
    Err(Failure::Run("worker is not built yet".into()))
}

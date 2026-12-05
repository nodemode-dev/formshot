use crate::{Failure, Outcome};

/// `formshot-engine farm token|workers|submit ...`.
pub(crate) fn run(args: &[String]) -> Outcome {
    let _ = args;
    Err(Failure::Run("farm is not built yet".into()))
}

//! Valid configurations: the rules compiled against option and choice positions, a depth-first search that prunes a
//! branch as soon as two chosen options break a rule, listing, and finding the nearest valid configuration.

use super::{Configurator, RuleKind};

/// Most choices one search tries before it stops and reports an incomplete answer.
pub const SEARCH_BUDGET: u64 = 4_000_000;

struct Constraint {
    a: usize,
    choice: usize,
    b: usize,
    allowed: Vec<bool>,
}

/// The options that have choices (positions), with the rules between them compiled for the search. Rules naming a
/// missing option or choice, or an option and itself, are left out (`config.check` reports them).
pub struct Space {
    /// Index in `Configurator::options` of each position.
    pub options: Vec<usize>,
    /// Number of choices at each position.
    pub sizes: Vec<usize>,
    checks: Vec<Vec<Constraint>>,
}

/// Every valid configuration up to a limit, with the full count.
#[derive(Clone, Debug, Default)]
pub struct Listing {
    /// Choice index per position, in search order.
    pub configurations: Vec<Vec<usize>>,
    /// Valid configurations found (all of them when `complete`).
    pub total: u64,
    /// False when the search budget ran out before every combination was seen.
    pub complete: bool,
}

struct Search<'a> {
    space: &'a Space,
    order: Vec<Vec<usize>>,
    steps: u64,
    budget: u64,
    out_of_budget: bool,
}

impl Search<'_> {
    fn run(&mut self, p: usize, assign: &mut Vec<usize>, visit: &mut dyn FnMut(&[usize]) -> bool) -> bool {
        if p == self.order.len() {
            return visit(assign);
        }
        for k in 0..self.order[p].len() {
            if self.steps >= self.budget {
                self.out_of_budget = true;
                return false;
            }
            self.steps += 1;
            assign.push(self.order[p][k]);
            let keep = if self.space.consistent(assign, p) { self.run(p + 1, assign, visit) } else { true };
            assign.pop();
            if !keep {
                return false;
            }
        }
        true
    }
}

impl Space {
    /// Compiles the configurator's options and rules.
    pub fn new(cfg: &Configurator) -> Self {
        let options: Vec<usize> = (0..cfg.options.len()).filter(|&i| !cfg.options[i].choices.is_empty()).collect();
        let sizes = options.iter().map(|&i| cfg.options[i].choices.len()).collect();
        let mut checks: Vec<Vec<Constraint>> = options.iter().map(|_| Vec::new()).collect();
        let pos = |id: &str| options.iter().position(|&i| cfg.options[i].id == id);
        for r in &cfg.rules {
            let (Some(a), Some(b)) = (pos(&r.option), pos(&r.target)) else { continue };
            if a == b {
                continue;
            }
            let (oa, ob) = (&cfg.options[options[a]], &cfg.options[options[b]]);
            let Some(choice) = oa.choice_index(&r.choice) else { continue };
            if r.choices.iter().any(|c| ob.choice_index(c).is_none()) {
                continue;
            }
            if r.kind == RuleKind::Requires && r.choices.is_empty() {
                continue;
            }
            let allowed = ob.choices.iter().map(|c| r.allows(&c.id)).collect();
            checks[a.max(b)].push(Constraint { a, choice, b, allowed });
        }
        Self { options, sizes, checks }
    }

    /// Position of an option index, when it has choices.
    pub fn position(&self, option: usize) -> Option<usize> {
        self.options.iter().position(|&i| i == option)
    }

    /// The choice in force at each position (selected, else default, else first).
    pub fn current(&self, cfg: &Configurator) -> Vec<usize> {
        self.options.iter().map(|&i| cfg.options[i].current().unwrap_or(0)).collect()
    }

    fn consistent(&self, assign: &[usize], p: usize) -> bool {
        self.checks[p].iter().all(|c| assign[c.a] != c.choice || c.allowed[assign[c.b]])
    }

    /// True when a full assignment keeps every rule.
    pub fn is_valid(&self, assign: &[usize]) -> bool {
        assign.len() == self.sizes.len() && (0..assign.len()).all(|p| assign[p] < self.sizes[p] && self.consistent(assign, p))
    }

    /// Every valid configuration in option and choice order, keeping the first `limit`.
    pub fn enumerate(&self, limit: usize, budget: u64) -> Listing {
        let order = self.sizes.iter().map(|&n| (0..n).collect()).collect();
        let mut s = Search { space: self, order, steps: 0, budget, out_of_budget: false };
        let mut out = Listing::default();
        let mut assign = Vec::with_capacity(self.sizes.len());
        s.run(0, &mut assign, &mut |a| {
            out.total += 1;
            if out.configurations.len() < limit {
                out.configurations.push(a.to_vec());
            }
            true
        });
        out.complete = !s.out_of_budget;
        out
    }

    /// The first valid configuration with the `fixed` positions on their choices, trying each other position's
    /// `prefer` choice before the rest in order. `Err(true)` when the budget ran out, `Err(false)` when none exists.
    pub fn first(&self, fixed: &[(usize, usize)], prefer: &[usize], budget: u64) -> Result<Vec<usize>, bool> {
        self.first_counted(fixed, prefer, budget).0
    }

    fn first_counted(&self, fixed: &[(usize, usize)], prefer: &[usize], budget: u64) -> (Result<Vec<usize>, bool>, u64) {
        let order = (0..self.sizes.len())
            .map(|p| match fixed.iter().find(|f| f.0 == p) {
                Some(&(_, c)) => vec![c],
                None => {
                    let want = prefer.get(p).copied().filter(|&c| c < self.sizes[p]);
                    want.into_iter().chain((0..self.sizes[p]).filter(|&c| Some(c) != want)).collect()
                }
            })
            .collect();
        let mut s = Search { space: self, order, steps: 0, budget, out_of_budget: false };
        let mut found = None;
        let mut assign = Vec::with_capacity(self.sizes.len());
        s.run(0, &mut assign, &mut |a| {
            found = Some(a.to_vec());
            false
        });
        (found.ok_or(s.out_of_budget), s.steps)
    }

    /// For each position and choice, whether some valid configuration uses it (`None` when the budget, shared by every
    /// search this makes, ran out before that was known).
    pub fn reachable(&self, budget: u64) -> Vec<Vec<Option<bool>>> {
        let mut seen: Vec<Vec<Option<bool>>> = self.sizes.iter().map(|&n| vec![None; n]).collect();
        let prefer = vec![0; self.sizes.len()];
        let (any, mut spent) = self.first_counted(&[], &prefer, budget);
        match any {
            Err(true) => return seen,
            Err(false) => return self.sizes.iter().map(|&n| vec![Some(false); n]).collect(),
            Ok(a) => {
                for (q, &k) in a.iter().enumerate() {
                    seen[q][k] = Some(true);
                }
            }
        }
        for p in 0..self.sizes.len() {
            for c in 0..self.sizes[p] {
                if seen[p][c].is_some() || spent >= budget {
                    continue;
                }
                let (r, steps) = self.first_counted(&[(p, c)], &prefer, budget - spent);
                spent += steps;
                match r {
                    Ok(a) => {
                        for (q, &k) in a.iter().enumerate() {
                            seen[q][k] = Some(true);
                        }
                    }
                    Err(false) => seen[p][c] = Some(false),
                    Err(true) => {}
                }
            }
        }
        seen
    }

    /// A configuration's name: "<option> <choice>" for each option, joined by " - ".
    pub fn name(&self, cfg: &Configurator, assign: &[usize]) -> String {
        self.options
            .iter()
            .zip(assign)
            .map(|(&i, &c)| {
                let o = &cfg.options[i];
                format!("{} {}", label(&o.name, &o.id), label(&o.choices[c].name, &o.choices[c].id))
            })
            .collect::<Vec<_>>()
            .join(" - ")
    }

    /// `{option id: choice id}` of a configuration.
    pub fn selection(&self, cfg: &Configurator, assign: &[usize]) -> Vec<(String, String)> {
        self.options.iter().zip(assign).map(|(&i, &c)| (cfg.options[i].id.clone(), cfg.options[i].choices[c].id.clone())).collect()
    }
}

fn label<'a>(name: &'a str, id: &'a str) -> &'a str {
    match name.trim() {
        "" => id,
        n => n,
    }
}

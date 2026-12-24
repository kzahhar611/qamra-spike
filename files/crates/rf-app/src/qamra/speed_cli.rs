//! `rustyfiles.exe --speed-test <results.json>`: the speed test of Settings from a script, with every comparison three times, and the
//! task manager against Windows' own. The figures on the site come from this, so anyone can run the same thing on their PC.
//! Opens and closes windows for some minutes; its test files are under [`crate::bench::bench_dir`] and are removed at the end.

use std::path::{Path, PathBuf};
use std::sync::atomic::AtomicBool;
use std::time::Duration;

use rf_win::bench::{App, AppKind, OpenResult};

pub const ARG: &str = "--speed-test";

#[derive(serde::Serialize)]
struct Side {
    exe: String,
    runs: Vec<OpenResult>,
    error: Option<String>,
}

#[derive(serde::Serialize)]
struct Report {
    results: crate::bench::Results,
    task_manager: Side,
    windows_task_manager: Side,
}

/// Each start is a cold one: the process of the run before is ended first. (Sigma's rules fit a task manager: the window is found by
/// its process, not by a folder's name.) One uncounted start each, then five in turns.
fn task_managers(ours: PathBuf) -> (Side, Side) {
    let system = std::env::var_os("SystemRoot").map_or_else(|| PathBuf::from(r"C:\Windows"), PathBuf::from);
    let mut sides = [ours, system.join(r"System32\Taskmgr.exe")].map(|exe| (App { kind: AppKind::Sigma, exe, env: Vec::new() }, Side { exe: String::new(), runs: Vec::new(), error: None }));
    for round in 0..=5 {
        for (app, side) in &mut sides {
            side.exe = app.exe.file_name().unwrap_or_default().to_string_lossy().into_owned();
            if side.error.is_some() {
                continue;
            }
            match rf_win::bench::measure_launch(app, std::ffi::OsStr::new(""), "", Duration::from_millis(500), Duration::from_secs(30), &AtomicBool::new(false)) {
                Ok(r) => {
                    std::thread::sleep(Duration::from_millis(700));
                    rf_win::bench::end_process(r.pid, &app.exe);
                    if round > 0 {
                        side.runs.push(r);
                    }
                }
                Err(e) => side.error = Some(format!("{e:#}")),
            }
            std::thread::sleep(Duration::from_millis(1000));
        }
    }
    let [a, b] = sides;
    (a.1, b.1)
}

fn write(out: &Path) -> anyhow::Result<()> {
    use crate::bench::{OpenTest, Plan, rustyfiles_app, rustyfiles_warm_app};
    let mut apps = vec![rustyfiles_app(), rustyfiles_warm_app()];
    apps.extend(rf_win::bench::detect().into_iter().filter(|a| a.kind == AppKind::Explorer));
    let plan = Plan { apps, open: vec![OpenTest::Files1k, OpenTest::Files10k, OpenTest::Files100k], copy: true, engines: true, thorough: true };
    let results = crate::bench::run(&plan, &|p| log::info!("speed test: {p:?}"), &AtomicBool::new(false))?;
    let (task_manager, windows_task_manager) = task_managers(std::env::current_exe()?.with_file_name("argus.exe"));
    std::fs::write(out, serde_json::to_vec_pretty(&Report { results, task_manager, windows_task_manager })?)?;
    Ok(())
}

pub fn run(args: &[std::ffi::OsString]) -> i32 {
    let Some(out) = args.first().map(PathBuf::from) else { return 2 };
    match write(&out) {
        Ok(()) => 0,
        Err(e) => {
            let _ = std::fs::write(&out, serde_json::json!({ "error": format!("{e:#}") }).to_string());
            1
        }
    }
}

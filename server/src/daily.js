// Runs the database's daily jobs (store access reminders and expiry, admin
// summary) once a day, for projects where pg_cron is not turned on. The
// database records each day's run, so this and pg_cron never both run them.
const HOUR = 60 * 60 * 1000;

/**
 * Calls run_daily_jobs() now and then every hour; the database skips all but
 * the first call each day (UTC). Returns a stop function.
 */
function startDailyJobs(admin, {every = HOUR, log = console} = {}) {
  let running = false;
  const tick = async () => {
    if (running) return;
    running = true;
    try {
      const {data, error} = await admin.rpc('run_daily_jobs');
      if (error) log.error(`daily jobs failed: ${error.message}`);
      else if (data && !data.skipped) log.log(`daily jobs ran: ${JSON.stringify(data)}`);
    } catch (e) {
      log.error(`daily jobs failed: ${e.message}`);
    } finally {
      running = false;
    }
  };
  tick();
  const timer = setInterval(tick, every);
  timer.unref?.();
  return () => clearInterval(timer);
}

module.exports = {startDailyJobs};

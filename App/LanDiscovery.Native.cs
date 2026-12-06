using System;
using System.Diagnostics;
using System.Threading;
using System.Threading.Tasks;
namespace TechMaster {
    // Records WHEN an asynchronous probe actually completed, on the completing thread, instead of when the scheduler next looks at it.
    // The timestamp is published exactly once (first writer wins) with Stopwatch.GetTimestamp (monotonic, never a wall clock).
    public sealed class LanProbeClock {
        private long completedAt;
        public static LanProbeClock Attach(Task task) {
            if (task == null) { throw new ArgumentNullException("task"); }
            LanProbeClock clock = new LanProbeClock();
            task.ContinueWith(delegate(Task t) {
                Exception ignored = t.Exception;
                long now = Stopwatch.GetTimestamp();
                if (now == 0) { now = 1; }
                Interlocked.CompareExchange(ref clock.completedAt, now, 0);
            }, TaskContinuationOptions.ExecuteSynchronously);
            return clock;
        }
        public bool IsCompleted { get { return Interlocked.Read(ref completedAt) != 0; } }
        public long CompletedTimestamp { get { return Interlocked.Read(ref completedAt); } }
    }
}

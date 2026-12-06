using System;
using System.Diagnostics;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Threading;
using System.Threading.Tasks;
namespace TechMaster {
    // Records a monotonic completion-CALLBACK timestamp for an asynchronous probe, instead of the time the scheduler next looks at it.
    // The continuation is registered with ExecuteSynchronously right after the operation is launched, so it normally runs inline on the completing
    // thread; this is not a guarantee of the exact state-transition instant (a task already completed at registration is stamped at registration).
    // The value is therefore conservative: it can only be later than the true completion, never earlier. It is published exactly once (first
    // writer wins) with Stopwatch.GetTimestamp (monotonic, never a wall clock).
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
        // A clock whose completion time is given by the caller (an injected, independent timeline; used by tests).
        public static LanProbeClock CompletedAt(long timestamp) {
            LanProbeClock clock = new LanProbeClock();
            clock.completedAt = timestamp == 0 ? 1 : timestamp;
            return clock;
        }
        public bool IsCompleted { get { return Interlocked.Read(ref completedAt) != 0; } }
        public long CompletedTimestamp { get { return Interlocked.Read(ref completedAt); } }
    }
    // A launched probe. StartedAt is taken immediately before the operation is launched and the clock is attached in the same method,
    // so no scripting-host pause can fall between the launch and the completion record.
    public sealed class LanProbeLaunch {
        public long StartedAt;
        public Task Task;
        public IDisposable Handle;
        public LanProbeClock Clock;
        public static LanProbeLaunch StartTcp(IPAddress address, int port) {
            TcpClient client = new TcpClient();
            LanProbeLaunch launch = new LanProbeLaunch();
            try {
                launch.StartedAt = Stopwatch.GetTimestamp();
                launch.Task = client.ConnectAsync(address, port);
                launch.Clock = LanProbeClock.Attach(launch.Task);
            } catch { client.Dispose(); throw; }
            launch.Handle = client;
            return launch;
        }
        public static LanProbeLaunch StartPing(IPAddress address, int timeoutMs) {
            Ping ping = new Ping();
            LanProbeLaunch launch = new LanProbeLaunch();
            try {
                launch.StartedAt = Stopwatch.GetTimestamp();
                launch.Task = ping.SendPingAsync(address, timeoutMs);
                launch.Clock = LanProbeClock.Attach(launch.Task);
            } catch { ping.Dispose(); throw; }
            launch.Handle = ping;
            return launch;
        }
    }
}

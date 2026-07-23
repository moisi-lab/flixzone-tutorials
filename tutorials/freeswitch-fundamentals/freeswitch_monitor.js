// freeswitch_monitor.js
// FreeSWITCH event monitor using Node.js + modesl

const esl = require('modesl');

const connection = new esl.Connection('127.0.0.1', 8021, 'YOUR_SECURE_ESL_PASSWORD', () => {
    console.log(`[${timestamp()}] Connected to FreeSWITCH via ESL`);

    // Get initial status
    connection.api('status', (result) => {
        console.log(`\n--- FreeSWITCH Status ---\n${result.getBody()}\n`);
    });

    // Subscribe to events
    connection.subscribe([
        'CHANNEL_CREATE',
        'CHANNEL_ANSWER',
        'CHANNEL_HANGUP_COMPLETE'
    ], () => {
        console.log(`[${timestamp()}] Subscribed to call events`);
    });
});

// Track active calls
const activeCalls = new Map();

connection.on('esl::event::CHANNEL_CREATE::*', (event) => {
    const uuid = event.getHeader('Unique-ID');
    const caller = event.getHeader('Caller-Caller-ID-Number') || 'unknown';
    const dest = event.getHeader('Caller-Destination-Number') || 'unknown';
    const direction = event.getHeader('Call-Direction') || 'unknown';

    activeCalls.set(uuid, { caller, dest, direction, created: new Date() });
    console.log(`[${timestamp()}] NEW: ${caller} -> ${dest} (${direction}) [${activeCalls.size} active]`);
});

connection.on('esl::event::CHANNEL_ANSWER::*', (event) => {
    const uuid = event.getHeader('Unique-ID');
    const call = activeCalls.get(uuid);
    if (call) {
        console.log(`[${timestamp()}] ANSWER: ${call.caller} -> ${call.dest}`);
    }
});

connection.on('esl::event::CHANNEL_HANGUP_COMPLETE::*', (event) => {
    const uuid = event.getHeader('Unique-ID');
    const cause = event.getHeader('Hangup-Cause') || 'unknown';
    const duration = event.getHeader('variable_billsec') || '0';
    const call = activeCalls.get(uuid);

    if (call) {
        activeCalls.delete(uuid);
        console.log(
            `[${timestamp()}] HANGUP: ${call.caller} -> ${call.dest} ` +
            `Duration=${duration}s Cause=${cause} [${activeCalls.size} active]`
        );
    }
});

connection.on('error', (error) => {
    console.error(`[${timestamp()}] ESL Error:`, error);
});

function timestamp() {
    return new Date().toISOString().replace('T', ' ').substring(0, 19);
}

// Originate a call example (uncomment to use):
// connection.api('originate user/1001 &echo()', (result) => {
//     console.log('Originate result:', result.getBody());
// });

import { writeSync } from "node:fs";

async function tui(api) {
  if (process.env.TERM_PROGRAM !== "rex" || !process.stdout.isTTY || process.env.TMUX) return;

  const active = new Set();
  const pending = new Map();
  let result;
  let last;

  function report(state, kind, message) {
    const payload = `state=${state}:id=opencode:app=opencode${kind ? `:kind=${kind}` : ""}${message ? `:msg=${Buffer.from(message).toString("base64")}` : ""}`;
    if (payload === last) return;
    // Write to the TUI's terminal directly, bypassing OpenTUI's stdout capture.
    try {
      writeSync(1, `\x1b]7501;${payload}\x1b\\`);
      last = payload;
    } catch {
      // The terminal can disappear while OpenCode is shutting down.
    }
  }

  function refresh() {
    const prompt = pending.values().next().value;
    if (prompt) {
      report("blocked", prompt.kind, prompt.kind === "permission" ? "Permission needs approval" : "Question needs an answer");
    } else if (active.size) {
      report("working");
    } else if (result) {
      report(result.state, undefined, result.state === "done" ? "Response ready" : "Session failed");
    } else {
      report("idle");
    }
  }

  function on(event, handler) {
    api.lifecycle.onDispose(api.event.on(event, ({ properties }) => handler(properties)));
  }

  function isPrimary(sessionID) {
    return !api.state.session.get(sessionID)?.parentID;
  }

  function clearPrompts(sessionID) {
    for (const [id, prompt] of pending) {
      if (prompt.sessionID === sessionID) pending.delete(id);
    }
  }

  for (const kind of ["permission", "question"]) {
    on(`${kind}.asked`, ({ id, sessionID }) => {
      pending.set(id, { kind, sessionID });
      refresh();
    });
    on(`${kind}.replied`, ({ requestID }) => {
      if (pending.delete(requestID)) refresh();
    });
  }
  on("question.rejected", ({ requestID }) => {
    if (pending.delete(requestID)) refresh();
  });

  on("session.status", ({ sessionID, status }) => {
    if (!isPrimary(sessionID)) return;
    if (status.type === "busy" || status.type === "retry") {
      if (!active.has(sessionID)) result = undefined;
      active.add(sessionID);
    } else if (status.type === "idle" && active.delete(sessionID)) {
      clearPrompts(sessionID);
      result = { sessionID, state: "done" };
    } else {
      return;
    }
    refresh();
  });

  on("session.error", ({ sessionID, error }) => {
    if (!active.delete(sessionID)) return;
    clearPrompts(sessionID);
    result = error?.name === "MessageAbortedError" ? undefined : { sessionID, state: "error" };
    refresh();
  });

  on("session.deleted", ({ info }) => {
    active.delete(info.id);
    clearPrompts(info.id);
    if (result?.sessionID === info.id) result = undefined;
    refresh();
  });

  refresh();
  api.lifecycle.onDispose(() => report("clear"));
}

export default { id: "rex-tab-status", tui };

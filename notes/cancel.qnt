module cancel {
  var events: List[str]
  var cancelled: bool
  var result: str

  action init = all {
    events' = [], cancelled' = false, result' = "pending"
  }

  action advance(preserveExit: bool): bool = any {
    all {
      not(events.indices().exists(i => events[i] == "cancel")),
      result == "pending",
      events' = events.append("cancel"),
      cancelled' = not(preserveExit and events == ["exit78"]),
      result' = result
    },
    all {
      events == [] or events == ["cancel"],
      events' = events.append("exit78"),
      cancelled' = cancelled, result' = result
    },
    all {
      events.indices().exists(i => events[i] == "exit78"),
      result == "pending",
      events' = events.append("close"), cancelled' = cancelled,
      result' = if (cancelled) "cancel" else "timeout"
    },
    all { result != "pending", events' = events, cancelled' = cancelled, result' = result }
  }

  action current = advance(false)
  action fixed = advance(true)
  val correct = result == "pending" or
    result == (if (events[0] == "cancel") "cancel" else "timeout")
  val early = events == ["cancel", "exit78", "close"]
  val late = events == ["exit78", "cancel", "close"]
  val alone = events == ["exit78", "close"]
}

import Testing

/// The tests that wait in the application's loop, one at a time: a wait inside another's would take
/// the event that ends it.
@Suite(.serialized) enum WaitTests {}

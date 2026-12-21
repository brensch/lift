pub mod api;
mod early;
mod frb_generated;
mod logs;
mod registry;
pub mod store;

// The core allocates in small pieces all the time, and Android's own
// allocator (Scudo) is slow at that: with mimalloc a phone ran the same
// workouts in under half the time.
#[global_allocator]
static ALLOCATOR: mimalloc::MiMalloc = mimalloc::MiMalloc;

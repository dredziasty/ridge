use super::*;

#[test]
fn enforces_per_user_and_global_limits_and_releases_on_drop() {
    let limiter = ExportConcurrencyLimiter::new(2, 1);
    let u1 = Uuid::new_v4();
    let u2 = Uuid::new_v4();
    let u3 = Uuid::new_v4();

    let p1 = limiter.try_acquire(u1, false).expect("first user slot");
    assert!(matches!(
        limiter.try_acquire(u1, false),
        Err(RouteError::TooManyRequests(_))
    ));

    let p2 = limiter
        .try_acquire(u2, false)
        .expect("second user uses global slot");
    assert!(matches!(
        limiter.try_acquire(u3, false),
        Err(RouteError::TooManyRequests(_))
    ));

    drop(p1);
    let _p1_again = limiter
        .try_acquire(u1, false)
        .expect("slot released after drop");
    drop(p2);
}

#[test]
fn admin_bypasses_per_user_cap_up_to_global_limit() {
    let limiter = ExportConcurrencyLimiter::new(2, 1);
    let admin = Uuid::new_v4();

    let _p1 = limiter.try_acquire(admin, true).expect("admin slot 1");
    let _p2 = limiter.try_acquire(admin, true).expect("admin slot 2");
    assert!(matches!(
        limiter.try_acquire(admin, true),
        Err(RouteError::TooManyRequests(_))
    ));
}

use super::*;

#[test]
fn route_access_permissions_matrix() {
    assert!(RouteAccess::Owner.can_edit());
    assert!(RouteAccess::Owner.can_delete());
    assert!(RouteAccess::Owner.can_manage_shares());

    assert!(RouteAccess::Editor.can_edit());
    assert!(!RouteAccess::Editor.can_delete());
    assert!(!RouteAccess::Editor.can_manage_shares());

    assert!(!RouteAccess::Viewer.can_edit());
    assert!(!RouteAccess::Viewer.can_delete());
    assert!(!RouteAccess::Viewer.can_manage_shares());
}

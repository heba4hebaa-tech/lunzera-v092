/** Pure authorization and workflow rules shared by API middleware and tests. */
export function hasAdminAccess(userType: string | undefined): boolean {
  return userType === 'admin' || userType === 'staff';
}

export function canViewOrderTracking(userType: string | undefined): boolean {
  return userType === 'customer' || userType === 'courier' || hasAdminAccess(userType);
}

export const ORDER_STATUS_TRANSITIONS: Readonly<Record<string, readonly string[]>> = {
  pending: ['confirmed', 'cancelled'],
  confirmed: ['preparing', 'cancelled'],
  preparing: ['ready_for_delivery', 'cancelled'],
  ready_for_delivery: ['out_for_delivery', 'cancelled'],
  out_for_delivery: ['delivered', 'failed_delivery'],
  failed_delivery: ['ready_for_delivery', 'cancelled'],
  delivered: [],
  cancelled: []
};

export function canTransitionOrderStatus(from: string, to: string): boolean {
  return ORDER_STATUS_TRANSITIONS[from]?.includes(to) ?? false;
}

import test from 'node:test';
import assert from 'node:assert/strict';
import {
  canTransitionOrderStatus,
  canViewOrderTracking,
  hasAdminAccess,
  ORDER_STATUS_TRANSITIONS
} from '../src/access.policy';

test('admin access is limited to admin and staff roles', () => {
  assert.equal(hasAdminAccess('admin'), true);
  assert.equal(hasAdminAccess('staff'), true);
  for (const role of ['customer', 'courier', 'owner', '', undefined]) {
    assert.equal(hasAdminAccess(role), false, `role=${String(role)}`);
  }
});

test('tracking access accepts only supported account roles', () => {
  for (const role of ['customer', 'courier', 'admin', 'staff']) {
    assert.equal(canViewOrderTracking(role), true, `role=${role}`);
  }
  for (const role of ['guest', 'owner', '', undefined]) {
    assert.equal(canViewOrderTracking(role), false, `role=${String(role)}`);
  }
});

test('order transitions match the declared workflow and terminal states', () => {
  for (const [from, targets] of Object.entries(ORDER_STATUS_TRANSITIONS)) {
    for (const to of targets) assert.equal(canTransitionOrderStatus(from, to), true, `${from} -> ${to}`);
    assert.equal(canTransitionOrderStatus(from, from), false, `${from} -> same`);
  }
  assert.equal(canTransitionOrderStatus('pending', 'delivered'), false);
  assert.equal(canTransitionOrderStatus('delivered', 'cancelled'), false);
  assert.equal(canTransitionOrderStatus('cancelled', 'confirmed'), false);
  assert.equal(canTransitionOrderStatus('unknown', 'pending'), false);
});

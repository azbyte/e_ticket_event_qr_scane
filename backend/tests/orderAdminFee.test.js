const test = require('node:test');
const assert = require('node:assert/strict');
const { ADMIN_FEE_RATE, calculateAdminFee } = require('../src/controllers/orderController');
const { serializeOrder } = require('../src/utils/orderResponse');

test('biaya admin ditetapkan sistem sebesar 10% untuk order berbayar dan 0 untuk gratis', () => {
  assert.equal(ADMIN_FEE_RATE, 0.10);
  assert.equal(calculateAdminFee(0), 0);
  assert.equal(calculateAdminFee(-5000), 0);
  assert.equal(calculateAdminFee(10000), 1000);
  assert.equal(calculateAdminFee(50000), 5000);
  assert.equal(calculateAdminFee(125000), 12500);
  assert.equal(calculateAdminFee(333), 33.3);
});

test('serializeOrder mengirim service_fee dan grand_total sesuai hasil perhitungan backend', () => {
  const subtotal = 75000;
  const serviceFee = calculateAdminFee(subtotal);
  const grandTotal = Math.round((subtotal + serviceFee) * 100) / 100;

  const dto = serializeOrder({
    id: 'ord-1',
    order_number: 'ORD-1001',
    purchaser_id: 'usr-1',
    event_id: 'evt-1',
    status: 'PENDING_PAYMENT',
    subtotal,
    service_fee: serviceFee,
    grand_total: grandTotal,
    expires_at: '2026-12-10T10:00:00.000Z',
    created_at: '2026-12-03T10:00:00.000Z',
    updated_at: '2026-12-03T10:00:00.000Z',
    events: { title: 'Konser Uji' },
    order_items: [],
    order_payments: [
      {
        id: 'pay-1',
        order_id: 'ord-1',
        status: 'PENDING',
        amount: grandTotal,
        payment_reference: 'PAY-1',
        virtual_account_number: '8800123456',
        virtual_account_bank: 'BCA',
      },
    ],
  });

  assert.equal(dto.total_amount, 75000);
  assert.equal(dto.service_fee, 7500);
  assert.equal(dto.grand_total, 82500);
  assert.equal(dto.payment.amount, 82500);
});

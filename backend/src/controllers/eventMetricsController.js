const asyncHandler = require('express-async-handler');
const { query, getOne } = require('../config/db');
const { serializeEvent } = require('../utils/eventResponse');
const { serializeEventSummary } = require('../utils/eventSummary');
const { writeAuditLog } = require('../utils/auditLog');

const getOwnedEvent = async (eventId, user) => {
  const event = await getOne('SELECT id, created_by, status FROM events WHERE id = $1', [eventId]);
  if (!event) {
    const err = new Error('Event not found'); err.statusCode = 404; throw err;
  }
  if (user.role !== 'admin' && event.created_by !== user.id) {
    const err = new Error('You do not own this event'); err.statusCode = 403; throw err;
  }
  return event;
};

const countForEvent = async (table, eventId) => {
  const row = await getOne(`SELECT COUNT(*)::bigint AS cnt FROM ${table} WHERE event_id = $1`, [eventId]);
  return Number(row.cnt) || 0;
};

const buildSummary = async (event) => {
  const [ticketTypes, pendingOrders, participants, checkedIn] = await Promise.all([
    query('SELECT price, quota, sold, held FROM ticket_types WHERE event_id = $1', [event.id]),
    query('SELECT id FROM event_orders WHERE event_id = $1 AND status = $2', [event.id, 'PENDING_PAYMENT']),
    countForEvent('tickets', event.id),
    countForEvent('check_ins', event.id),
  ]);
  let totalTicketsSold = 0;
  let totalTicketsRemaining = 0;
  let grossSales = 0;
  for (const tt of ticketTypes) {
    const sold = Number(tt.sold) || 0;
    const held = Number(tt.held) || 0;
    totalTicketsSold += sold;
    totalTicketsRemaining += Math.max(0, Number(tt.quota) - sold - held);
    grossSales += Number(tt.price) * sold;
  }
  return serializeEventSummary(
    event,
    { ticketsSold: totalTicketsSold, ticketsRemaining: totalTicketsRemaining, grossSales },
    pendingOrders.length,
    participants,
    checkedIn,
  );
};

const getEventSummary = asyncHandler(async (req, res) => {
  const event = await getOwnedEvent(req.params.id, req.user);
  const summary = await buildSummary(event);
  res.json({ success: true, summary });
});

const getEventSummaries = asyncHandler(async (req, res) => {
  const rows = await query(
    `WITH owned_events AS (
       SELECT id, status FROM events WHERE created_by = $1
     ),
     ticket_type_totals AS (
       SELECT tt.event_id,
         SUM(tt.sold) AS tickets_sold,
         SUM(GREATEST(0, tt.quota - tt.sold - tt.held)) AS tickets_remaining,
         SUM(tt.price * tt.sold) AS gross_sales
       FROM ticket_types tt
       JOIN owned_events e ON e.id = tt.event_id
       GROUP BY tt.event_id
     ),
     pending_order_totals AS (
       SELECT eo.event_id, COUNT(*) AS pending_orders
       FROM event_orders eo
       JOIN owned_events e ON e.id = eo.event_id
       WHERE eo.status = 'PENDING_PAYMENT'
       GROUP BY eo.event_id
     ),
     participant_totals AS (
       SELECT t.event_id, COUNT(*) AS participants
       FROM tickets t
       JOIN owned_events e ON e.id = t.event_id
       GROUP BY t.event_id
     ),
     check_in_totals AS (
       SELECT ci.event_id, COUNT(*) AS checked_in
       FROM check_ins ci
       JOIN owned_events e ON e.id = ci.event_id
       GROUP BY ci.event_id
     )
     SELECT e.id, e.status,
       COALESCE(tt.tickets_sold, 0) AS tickets_sold,
       COALESCE(tt.tickets_remaining, 0) AS tickets_remaining,
       COALESCE(tt.gross_sales, 0) AS gross_sales,
       COALESCE(po.pending_orders, 0) AS pending_orders,
       COALESCE(pt.participants, 0) AS participants,
       COALESCE(ci.checked_in, 0) AS checked_in
     FROM owned_events e
     LEFT JOIN ticket_type_totals tt ON tt.event_id = e.id
     LEFT JOIN pending_order_totals po ON po.event_id = e.id
     LEFT JOIN participant_totals pt ON pt.event_id = e.id
     LEFT JOIN check_in_totals ci ON ci.event_id = e.id`,
    [req.user.id]
  );
  const summaries = rows.map((row) => serializeEventSummary(
    row,
    {
      ticketsSold: Number(row.tickets_sold) || 0,
      ticketsRemaining: Number(row.tickets_remaining) || 0,
      grossSales: Number(row.gross_sales) || 0,
    },
    Number(row.pending_orders) || 0,
    Number(row.participants) || 0,
    Number(row.checked_in) || 0
  ));
  res.json({ success: true, summaries });
});

const getOrganizerOverview = asyncHandler(async (req, res) => {
  const rows = await query(
    `SELECT e.*, ec.name AS category_name
     FROM events e LEFT JOIN event_categories ec ON ec.id = e.category_id
     WHERE e.created_by = $1 ORDER BY e.updated_at DESC`,
    [req.user.id]
  );
  const aggregateRows = await query(
    `WITH owned_events AS (
       SELECT id FROM events WHERE created_by = $1
     )
     SELECT
       COUNT(*)::bigint AS event_count,
       COALESCE(SUM(tt.sold), 0)::bigint AS tickets_sold,
       COALESCE(SUM(po.pending_orders), 0)::bigint AS pending_orders,
       COALESCE(SUM(pt.participants), 0)::bigint AS participants,
       COALESCE(SUM(ci.checked_in), 0)::bigint AS checked_in,
       COALESCE(SUM(tt.gross_sales), 0)::numeric AS gross_sales
     FROM owned_events e
     LEFT JOIN (
       SELECT tt.event_id,
         SUM(tt.sold) AS sold,
         SUM(tt.price * tt.sold) AS gross_sales
       FROM ticket_types tt
       JOIN owned_events oe ON oe.id = tt.event_id
       GROUP BY tt.event_id
     ) tt ON tt.event_id = e.id
     LEFT JOIN (
       SELECT eo.event_id, COUNT(*) AS pending_orders
       FROM event_orders eo
       JOIN owned_events oe ON oe.id = eo.event_id
       WHERE eo.status = 'PENDING_PAYMENT'
       GROUP BY eo.event_id
     ) po ON po.event_id = e.id
     LEFT JOIN (
       SELECT t.event_id, COUNT(*) AS participants
       FROM tickets t
       JOIN owned_events oe ON oe.id = t.event_id
       GROUP BY t.event_id
     ) pt ON pt.event_id = e.id
     LEFT JOIN (
       SELECT ci.event_id, COUNT(*) AS checked_in
       FROM check_ins ci
       JOIN owned_events oe ON oe.id = ci.event_id
       GROUP BY ci.event_id
     ) ci ON ci.event_id = e.id`,
    [req.user.id]
  );
  const totals = aggregateRows[0] || {};
  const overview = {
    draft_count: 0, pending_review_count: 0, revision_count: 0, published_count: 0,
    tickets_sold: Number(totals.tickets_sold) || 0,
    pending_orders: Number(totals.pending_orders) || 0,
    participants: Number(totals.participants) || 0,
    checked_in: Number(totals.checked_in) || 0,
    gross_sales: Number(totals.gross_sales) || 0,
    recent_events: [],
  };
  for (const event of rows) {
    const status = String(event.status || '').toUpperCase();
    if (status === 'DRAFT') overview.draft_count += 1;
    if (status === 'PENDING_REVIEW') overview.pending_review_count += 1;
    if (status === 'REVISION_REQUESTED') overview.revision_count += 1;
    if (status === 'APPROVED' || status === 'PUBLISHED') overview.published_count += 1;
  }
  overview.recent_events = rows.slice(0, 5).map((event) => serializeEvent({
    ...event,
    event_categories: event.category_name ? [{ name: event.category_name }] : [],
  }));
  res.json({ success: true, overview });
});

const toUtcDateKey = (value) => {
  if (!value) return null;
  const date = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(date.getTime())) return null;
  return date.toISOString().slice(0, 10);
};

const getEventSalesPoints = asyncHandler(async (req, res) => {
  await getOwnedEvent(req.params.id, req.user);
  const start = new Date();
  start.setUTCHours(0, 0, 0, 0);
  start.setUTCDate(start.getUTCDate() - 6);
  const startIso = start.toISOString();
  const [tickets, checkIns] = await Promise.all([
    query(
      `SELECT COALESCE(purchased_at, issued_at) AS purchased_at
       FROM tickets
       WHERE event_id = $1
         AND COALESCE(purchased_at, issued_at) >= $2
         AND COALESCE(status, 'active') NOT IN ('cancelled', 'revoked')`,
      [req.params.id, startIso]
    ),
    query(
      'SELECT checked_in_at FROM check_ins WHERE event_id = $1 AND checked_in_at >= $2',
      [req.params.id, startIso]
    ),
  ]);
  const byDate = {};
  for (let offset = 0; offset < 7; offset += 1) {
    const date = new Date(start);
    date.setUTCDate(start.getUTCDate() + offset);
    const key = date.toISOString().slice(0, 10);
    byDate[key] = { tickets: 0, check_ins: 0 };
  }
  for (const ticket of tickets) {
    const key = toUtcDateKey(ticket.purchased_at);
    if (key && byDate[key]) byDate[key].tickets += 1;
  }
  for (const checkIn of checkIns) {
    const key = toUtcDateKey(checkIn.checked_in_at);
    if (key && byDate[key]) byDate[key].check_ins += 1;
  }
  res.json({ success: true, points: Object.entries(byDate).map(([date, counts]) => ({ date, ...counts })) });
});

const moderateEvent = asyncHandler(async (req, res) => {
  const requested = String(req.body.status || '').toUpperCase();
  const allowed = ['APPROVED', 'REVISION_REQUESTED', 'REJECTED', 'SUSPENDED', 'PUBLISHED'];
  const note = typeof req.body.note === 'string'
    ? req.body.note.trim()
    : (typeof req.body.reason === 'string' ? req.body.reason.trim() : '');
  if (!allowed.includes(requested)) {
    res.status(400);
    throw new Error('Invalid moderation decision');
  }
  // `PUBLISHED` adalah status tayang hasil auto-publish; fungsi database
  // `moderate_event` memakai keputusan `APPROVED` untuk memulihkan event yang
  // ditangguhkan. Petakan agar klien Flutter (yang mengirim `PUBLISHED` saat
  // restore) tidak mendapat 400.
  const status = requested === 'PUBLISHED' ? 'APPROVED' : requested;
  if (status !== 'APPROVED' && note.length === 0) {
    res.status(400);
    throw new Error('A moderation note is required for this decision');
  }
  const rpc = await query(
    `SELECT public.moderate_event($1, $2, $3, $4, $5)`,
    [req.params.id, req.user.id, req.user.email, status, note || null]
  );
  if (!rpc.length) {
    res.status(404);
    throw new Error('Event not found');
  }

  await writeAuditLog({
    actor: req.user,
    action: status === 'SUSPENDED' ? 'SUSPEND_EVENT' : (status === 'PUBLISHED' || status === 'APPROVED' ? 'RESTORE_EVENT' : `MODERATE_EVENT_${status}`),
    entityType: 'EVENT',
    entityId: req.params.id,
    reason: note || null,
    details: `Moderation decision: ${status}${note ? ` - ${note}` : ''}`,
    metadata: { status, note },
  });

  // Function mengembalikan composite SETOF events; ambil ulang baris agar
  // response berbentuk objek konsisten dengan endpoint event lain.
  const updated = await getOne(
    `SELECT e.*, c.name AS category_name
     FROM events e LEFT JOIN event_categories c ON c.id = e.category_id
     WHERE e.id = $1`,
    [req.params.id]
  );
  if (!updated) {
    res.status(404);
    throw new Error('Event not found');
  }
  res.json({
    success: true,
    event: serializeEvent({
      ...updated,
      event_categories: updated.category_name ? [{ name: updated.category_name }] : null,
    }),
  });
});

module.exports = {
  getEventSummary,
  getEventSummaries,
  getOrganizerOverview,
  getEventSalesPoints,
  moderateEvent,
};

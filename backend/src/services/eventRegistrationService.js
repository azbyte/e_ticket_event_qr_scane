const { query, getOne } = require('../config/db');
const { buildAttendeeRegistrationCsv } = require('../utils/attendeeCsv');
const { normalizeAttendeeFields } = require('../utils/eventValidation');

/**
 * Data peserta yang tersimpan untuk sebuah event, beserta status pembayaran.
 *
 * Satu sumber kebenaran untuk daftar, pencarian, dan ekspor CSV pada halaman
 * Detail Event Organizer (`GET /events/:id/registrations` dan
 * `GET /events/:id/registrations/export`), sehingga angka dan isi berkas
 * selalu identik.
 *
 * Nomor urut didasarkan pada waktu pendaftaran dan ID sebagai pemutus seri,
 * bukan status pembayaran, sehingga tidak berubah saat status berubah.
 */

const baseSelect = `
  SELECT
    ROW_NUMBER() OVER (
      ORDER BY eo.created_at ASC, a.created_at ASC, eo.id ASC, a.id ASC
    ) AS registration_sequence,
    a.id                       AS attendee_id,
    a.name                     AS attendee_name,
    a.email                    AS attendee_email,
    a.phone                    AS attendee_phone,
    a.organization             AS attendee_organization,
    a.custom_fields            AS attendee_custom_fields,
    a.created_at               AS attendee_created_at,
    eo.id                      AS order_id,
    eo.order_number            AS order_number,
    eo.status::text            AS order_status,
    eo.created_at              AS order_created_at,
    eo.grand_total             AS order_grand_total,
    COALESCE(op.status::text, eo.status::text) AS payment_status,
    op.created_at              AS payment_started_at,
    op.paid_at                 AS paid_at,
    tt.name                    AS ticket_type_name,
    tt.price                   AS ticket_price,
    t.purchased_at             AS ticket_purchased_at
  FROM attendees a
  JOIN order_items oi  ON oi.id = a.order_item_id
  JOIN event_orders eo ON eo.id = oi.order_id
  LEFT JOIN ticket_types tt ON tt.id = oi.ticket_type_id
  LEFT JOIN tickets t ON t.attendee_id = a.id
  LEFT JOIN LATERAL (
    SELECT status, created_at, paid_at FROM order_payments
    WHERE order_id = eo.id
    ORDER BY created_at DESC
    LIMIT 1
  ) op ON true
  WHERE eo.event_id = $1
`;

/** Event milik Organizer (atau event apa pun untuk Admin). */
const findOwnedEvent = async (eventId, user) => {
  if (!user || !user.id) {
    const error = new Error('Authentication required');
    error.statusCode = 401;
    throw error;
  }
  const event = await getOne(
    'SELECT id, title, created_by, attendee_fields FROM events WHERE id = $1',
    [eventId]
  );
  if (!event) {
    const error = new Error('Event tidak ditemukan.');
    error.statusCode = 404;
    throw error;
  }
  // Otorisasi ditegakkan di server: Organizer hanya boleh membaca event
  // miliknya sendiri. Admin boleh membaca semua event (konsol tata kelola).
  if (user.role !== 'admin' && String(event.created_by) !== String(user.id)) {
    const error = new Error(
      'Anda tidak memiliki akses ke data peserta event ini.'
    );
    error.statusCode = 403;
    throw error;
  }
  return event;
};

/** True bila event tidak memiliki kategori tiket berbayar. */
const isFreeEvent = async (eventId) => {
  const row = await getOne(
    `SELECT COUNT(*)::int AS paid_types
     FROM ticket_types
     WHERE event_id = $1 AND price > 0`,
    [eventId]
  );
  return (row ? row.paid_types : 0) === 0;
};

/** Serialisasi satu baris untuk API (dan dasar isi CSV). */
const toAttendeeRecord = (row) => {
  const registeredAt =
    row.attendee_created_at || row.order_created_at || row.ticket_purchased_at;
  return {
    registration_sequence: Number(row.registration_sequence || 0),
    registration_number: row.order_number || '-',
    order_id: row.order_id || null,
    name: row.attendee_name || '-',
    email: row.attendee_email || '-',
    phone: row.attendee_phone || null,
    organization: row.attendee_organization || null,
    custom_fields: row.attendee_custom_fields || {},
    ticket_type: row.ticket_type_name || '-',
    ticket_price: Number(row.ticket_price || 0),
    payment_status: String(
      row.payment_status || row.order_status || 'PAID'
    ).toUpperCase(),
    registered_at: registeredAt ? new Date(registeredAt).toISOString() : null,
    payment_started_at: row.payment_started_at
      ? new Date(row.payment_started_at).toISOString()
      : null,
    paid_at: row.paid_at ? new Date(row.paid_at).toISOString() : null,
  };
};

/**
 * Daftar seluruh peserta yang tercatat pada event, apa pun status
 * pembayarannya.
 *
 * [search] mencakup **seluruh** peserta event tersebut (bukan hanya yang
 * ditampilkan pada halaman), dicocokkan pada nama atau email tanpa membedakan
 * huruf besar/kecil. Status pembayaran dikembalikan secara terpisah dan tidak
 * menyaring data.
 *
 * Urutan registration menempatkan pembayaran PAID lebih dulu, lalu mengikuti
 * `registration_sequence` yang tetap bebas dari status pembayaran.
 */
const listRegisteredAttendees = async (
  eventId,
  { search = '', order = 'registration' } = {}
) => {
  const free = await isFreeEvent(eventId);

  const orderBy =
    order === 'latest'
      ? `COALESCE(registered.attendee_created_at, registered.order_created_at) DESC NULLS LAST,
         registered.order_number DESC`
      : `CASE WHEN UPPER(registered.payment_status) = 'PAID' THEN 0 ELSE 1 END,
         registered.registration_sequence ASC`;

  const term = typeof search === 'string' ? search.trim() : '';
  const rows = await query(
    `SELECT * FROM (${baseSelect}) registered
     WHERE $2 = ''
        OR LOWER(COALESCE(registered.attendee_name, ''))  LIKE '%' || LOWER($2) || '%'
        OR LOWER(COALESCE(registered.attendee_email, '')) LIKE '%' || LOWER($2) || '%'
     ORDER BY ${orderBy}`,
    [eventId, term]
  );

  return { free, attendees: rows.map(toAttendeeRecord) };
};

/** Nama berkas informatif: `data_peserta_<nama-event>.csv`. */
const buildCsvFileName = (eventTitle) => {
  const slug = String(eventTitle || 'event')
    .toLowerCase()
    .normalize('NFKD')
    // Buang aksen/diakritik agar nama berkas aman di semua sistem berkas.
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
  return `data_peserta_${slug || 'event'}.csv`;
};

/**
 * Susun CSV dari field form dan metadata pendaftaran/pembayaran event.
 */
const buildCsv = (attendees, fields) =>
  buildAttendeeRegistrationCsv(fields, attendees);

const getAttendeeFieldDefinitions = (rawFields) => {
  return normalizeAttendeeFields(rawFields);
};

module.exports = {
  findOwnedEvent,
  isFreeEvent,
  listRegisteredAttendees,
  getAttendeeFieldDefinitions,
  buildCsvFileName,
  buildCsv,
};

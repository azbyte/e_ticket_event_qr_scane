const { query, getOne } = require('../config/db');

/**
 * Data peserta yang **berhasil mendaftar** pada sebuah event.
 *
 * Satu sumber kebenaran untuk daftar, pencarian, dan ekspor CSV pada halaman
 * Detail Event Organizer (`GET /events/:id/registrations` dan
 * `GET /events/:id/registrations/export`), sehingga angka dan isi berkas
 * selalu identik.
 *
 * Definisi "berhasil mendaftar" mengikuti status yang benar-benar tercatat:
 *  - event berbayar → hanya peserta dengan pembayaran berhasil
 *    (`order_payments.status = 'PAID'`, atau pesanan berstatus `PAID` bila
 *    baris pembayaran belum terbentuk pada order lama);
 *  - event gratis (tidak ada kategori tiket berharga > 0) → cukup pesanan
 *    diterima (`PAID`, atau `PENDING_PAYMENT` dengan total 0) karena
 *    pendaftaran gratis tidak melewati pembayaran.
 * Pesanan `EXPIRED`/`CANCELLED` dan pembayaran `PENDING`/`FAILED` tidak pernah
 * dihitung sebagai peserta terdaftar.
 *
 * Nomor urut pendaftaran memakai `event_orders.order_number` (urutan pendaftaran
 * asli), bukan urutan pembayaran, sehingga tidak berubah ketika peserta lain
 * membayar lebih dulu.
 */

const baseSelect = `
  SELECT
    a.id                       AS attendee_id,
    a.name                     AS attendee_name,
    a.email                    AS attendee_email,
    a.phone                    AS attendee_phone,
    a.created_at               AS attendee_created_at,
    eo.id                      AS order_id,
    eo.order_number            AS order_number,
    eo.status::text            AS order_status,
    eo.created_at              AS order_created_at,
    eo.grand_total             AS order_grand_total,
    COALESCE(op.status::text, eo.status::text) AS payment_status,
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
    SELECT status, paid_at FROM order_payments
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
    'SELECT id, title, created_by FROM events WHERE id = $1',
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
    registration_number: row.order_number || '-',
    order_id: row.order_id || null,
    name: row.attendee_name || '-',
    email: row.attendee_email || '-',
    phone: row.attendee_phone || null,
    ticket_type: row.ticket_type_name || '-',
    ticket_price: Number(row.ticket_price || 0),
    payment_status: String(
      row.payment_status || row.order_status || 'PAID'
    ).toUpperCase(),
    registered_at: registeredAt ? new Date(registeredAt).toISOString() : null,
    paid_at: row.paid_at ? new Date(row.paid_at).toISOString() : null,
  };
};

/**
 * Daftar peserta yang memenuhi kriteria "berhasil mendaftar".
 *
 * [search] mencakup **seluruh** peserta event tersebut (bukan hanya yang
 * ditampilkan pada halaman), dicocokkan pada nama atau email tanpa membedakan
 * huruf besar/kecil. Filter status tetap diterapkan lebih dulu sehingga
 * pencarian tidak pernah mengembalikan peserta yang belum berhasil.
 *
 * [order] menentukan urutan:
 *  - `latest`       → waktu pendaftaran terbaru lebih dulu (tampilan layar);
 *  - `registration` → nomor urut pendaftaran asli (isi CSV), sehingga urutan
 *    tidak berubah karena peserta lain membayar lebih dulu.
 */
const listRegisteredAttendees = async (
  eventId,
  { search = '', order = 'latest' } = {}
) => {
  const free = await isFreeEvent(eventId);
  const successClause = free
    ? `(
         UPPER(COALESCE(op.status::text, eo.status::text)) = 'PAID'
         OR UPPER(eo.status::text) = 'PAID'
         OR (
           UPPER(eo.status::text) = 'PENDING_PAYMENT'
           AND COALESCE(eo.grand_total, 0) = 0
         )
       )`
    : `(
         UPPER(COALESCE(op.status::text, '')) = 'PAID'
         OR UPPER(eo.status::text) = 'PAID'
       )`;

  const orderBy =
    order === 'registration'
      ? `registered.order_number ASC, registered.attendee_created_at ASC`
      : `COALESCE(registered.attendee_created_at, registered.order_created_at) DESC NULLS LAST,
         registered.order_number DESC`;

  const term = typeof search === 'string' ? search.trim() : '';
  const rows = await query(
    `SELECT * FROM (${baseSelect} AND ${successClause}) registered
     WHERE $2 = ''
        OR LOWER(COALESCE(registered.attendee_name, ''))  LIKE '%' || LOWER($2) || '%'
        OR LOWER(COALESCE(registered.attendee_email, '')) LIKE '%' || LOWER($2) || '%'
     ORDER BY ${orderBy}`,
    [eventId, term]
  );

  return { free, attendees: rows.map(toAttendeeRecord) };
};

const escapeCsvValue = (value) => {
  if (value === null || value === undefined) return '';
  let text = String(value);
  // Cegah formula injection saat dibuka di Excel/Sheets.
  if (/^[=+\-@\t\r]/.test(text)) text = `'${text}`;
  if (/[",\n\r]/.test(text)) text = `"${text.replace(/"/g, '""')}"`;
  return text;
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

const CSV_HEADERS = [
  'No',
  'Nama Peserta',
  'Email',
  'Nomor Telepon',
  'Kategori Tiket',
  'Harga Tiket',
  'Status Pembayaran',
  'Waktu Pendaftaran',
  'Waktu Pembayaran Berhasil',
];

/**
 * Susun CSV dari daftar peserta.
 *
 * Waktu ditulis `YYYY-MM-DD HH:mm` pada zona waktu aplikasi (WIB) agar terbaca
 * sebagai tanggal oleh Excel, bukan teks ISO. Berkas diawali BOM UTF-8 supaya
 * karakter non-ASCII (mis. nama dengan tanda diakritik) tidak rusak.
 */
const buildCsv = (attendees, { timeZone = 'Asia/Jakarta' } = {}) => {
  const stamp = (iso) => {
    if (!iso) return '';
    try {
      const parts = new Intl.DateTimeFormat('en-CA', {
        timeZone,
        year: 'numeric',
        month: '2-digit',
        day: '2-digit',
        hour: '2-digit',
        minute: '2-digit',
        hour12: false,
      }).formatToParts(new Date(iso));
      const get = (type) => parts.find((p) => p.type === type)?.value || '';
      return `${get('year')}-${get('month')}-${get('day')} ${get('hour')}:${get('minute')}`;
    } catch (_error) {
      return iso;
    }
  };

  const lines = [CSV_HEADERS.join(',')];
  attendees.forEach((attendee, index) => {
    lines.push(
      [
        escapeCsvValue(index + 1),
        escapeCsvValue(attendee.name),
        escapeCsvValue(attendee.email),
        escapeCsvValue(attendee.phone || ''),
        escapeCsvValue(attendee.ticket_type),
        escapeCsvValue(attendee.ticket_price),
        escapeCsvValue(attendee.payment_status),
        escapeCsvValue(stamp(attendee.registered_at)),
        escapeCsvValue(stamp(attendee.paid_at)),
      ].join(',')
    );
  });
  return `\uFEFF${lines.join('\r\n')}`;
};

module.exports = {
  findOwnedEvent,
  isFreeEvent,
  listRegisteredAttendees,
  buildCsvFileName,
  buildCsv,
  CSV_HEADERS,
};

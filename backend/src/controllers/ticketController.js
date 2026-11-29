const asyncHandler = require('express-async-handler');
const { query, getOne } = require('../config/db');
const { getAuthorizedOrder } = require('./orderController');
const { assertScanPermission, normalizeTicketStatus, commitCheckIn } = require('./checkInController');
const tokens = require('../services/ticketTokenService');
const emailService = require('../services/emailService');
const emailQueue = require('../services/emailQueue');
const ticketDesignService = require('../services/ticketDesignService');
const ticketCodeService = require('../services/ticketCodeService');
const { pdfContentDisposition } = require('../utils/ticketFilename');
const logger = require('../utils/logger');

const EVENT_SELECT = `t.*, e.id AS events_id, e.title AS events_title,
 e.description AS events_description, e.event_date AS events_event_date,
 e.end_date_time AS events_end_date_time, e.time_zone AS events_time_zone,
 e.location AS events_location, e.online_url AS events_online_url,
 e.event_format AS events_event_format, e.contact_info AS events_contact_info,
 e.organizer_name AS events_organizer_name, e.public_info AS events_public_info,
 e.status AS events_status, e.is_public AS events_is_public,
 e.created_by AS events_created_by, e.category_id AS events_category_id,
 e.created_at AS events_created_at, e.updated_at AS events_updated_at`;

const mapTicket = (row) => ({
  ...row,
  events: {
    id: row.events_id, title: row.events_title, description: row.events_description,
    event_date: row.events_event_date, end_date_time: row.events_end_date_time,
    time_zone: row.events_time_zone, location: row.events_location,
    online_url: row.events_online_url, event_format: row.events_event_format,
    contact_info: row.events_contact_info, organizer_name: row.events_organizer_name,
    public_info: row.events_public_info, status: row.events_status,
    is_public: row.events_is_public, created_by: row.events_created_by,
    category_id: row.events_category_id, created_at: row.events_created_at,
    updated_at: row.events_updated_at,
  },
});

/**
 * Bentuk tiket untuk response klien Flutter.
 *
 * Kontrak `TicketModel` memakai status `valid`/`checked_in` dan field
 * `attendee_name`/`attendee_email`/`order_id`, sedangkan kolom legacy menyimpan
 * `active`/`used` dan tidak memiliki `order_id`. Normalisasi dilakukan di layer
 * presentasi tanpa mengubah nilai di database.
 *
 * `event_title`/`ticket_type_name`/`event_date`/`event_location` ditambahkan
 * sebagai field datar agar aplikasi menampilkan nama event yang benar (bukan
 * UUID). Nilainya berasal dari JOIN `events`/`ticket_types` pada query tiket.
 */
const presentTicketForClient = async (row, { includeToken = false } = {}) => {
  const presented = await tokens.presentTicket(mapTicket(row), { includeToken });
  const eventTitle = row.events_title ?? row.event_title ?? null;
  return {
    ...presented,
    status: normalizeTicketStatus(row.status),
    ticket_code: row.ticket_code ?? null,
    event_title: eventTitle,
    ticket_type_name: row.ticket_type_name ?? null,
    event_date: row.events_event_date ?? row.event_date ?? null,
    event_location: row.events_location ?? row.location ?? null,
    event_online_url: row.events_online_url ?? row.online_url ?? null,
  };
};

const belongsToOrder = async (ticket, order) => {
  if (!order || !ticket.attendee_id) return false;
  const rows = await query(
    `SELECT 1 FROM attendees a JOIN order_items oi ON oi.id = a.order_item_id
     WHERE a.id = $1 AND oi.order_id = $2`, [ticket.attendee_id, order.id]
  );
  return rows.length > 0;
};

const resolveAccess = async (req, ticket) => {
  if (req.user?.role === 'admin') return { allowed: true, owner: false };
  if (req.user && ticket.user_id === req.user.id) return { allowed: true, owner: true };
  // order_id dapat dikirim lewat query (GET) atau body (POST kirim ulang email);
  // bila tidak ada, pakai order milik tiket (dipakai jalur unduh PDF).
  const orderIdFromRequest = typeof req.query.order_id === 'string'
    ? req.query.order_id
    : (typeof req.body?.order_id === 'string' ? req.body.order_id : null);
  const orderId = orderIdFromRequest || ticket.order_id || null;
  if (orderId) {
    const order = await getAuthorizedOrder(orderId, req.user, req.get('X-Order-Access-Token'));
    if (await belongsToOrder(ticket, order)) return { allowed: true, owner: true };
  }
  return { allowed: false, owner: false };
};

const getMyTickets = asyncHandler(async (req, res) => {
  const orderId = typeof req.query.order_id === 'string' ? req.query.order_id : null;
  let rows;
  if (!req.user) {
    if (!orderId) { res.status(401); throw new Error('Authentication or order access token required'); }
    const order = await getAuthorizedOrder(orderId, null, req.get('X-Order-Access-Token'));
    if (!order) { res.status(404); throw new Error('Order not found'); }
    rows = await query(
      `SELECT ${EVENT_SELECT},
              a.name AS attendee_name, a.email AS attendee_email, a.phone AS attendee_phone,
              oi.order_id AS order_id, tt.name AS ticket_type_name
       FROM tickets t JOIN events e ON e.id=t.event_id
       JOIN attendees a ON a.id=t.attendee_id JOIN order_items oi ON oi.id=a.order_item_id
       LEFT JOIN ticket_types tt ON tt.id=t.ticket_type_id
       WHERE oi.order_id=$1 ORDER BY t.purchased_at DESC`, [orderId]
    );
  } else {
    rows = await query(
      `SELECT ${EVENT_SELECT},
              a.name AS attendee_name, a.email AS attendee_email, a.phone AS attendee_phone,
              oi.order_id AS order_id, tt.name AS ticket_type_name
       FROM tickets t JOIN events e ON e.id=t.event_id
       LEFT JOIN attendees a ON a.id=t.attendee_id
       LEFT JOIN order_items oi ON oi.id=a.order_item_id
       LEFT JOIN ticket_types tt ON tt.id=t.ticket_type_id
       WHERE t.user_id=$1 ORDER BY t.purchased_at DESC`, [req.user.id]
    );
  }
  // Setiap baris tiket independen; penyajian token (HMAC + kemungkinan UPDATE
  // `token_hash` untuk tiket lama) tidak perlu dijalankan berurutan. Sebelumnya
  // loop `await` membuat waktu respons bertambah linear terhadap jumlah tiket.
  const tickets = await Promise.all(
    rows.map((row) => presentTicketForClient(row, { includeToken: true })),
  );
  res.json({ success: true, count: tickets.length, tickets });
});

const getTicketById = asyncHandler(async (req, res) => {
  const ticket = await getOne(
    `SELECT ${EVENT_SELECT},
            a.name AS attendee_name, a.email AS attendee_email, a.phone AS attendee_phone,
            oi.order_id AS order_id, tt.name AS ticket_type_name
     FROM tickets t JOIN events e ON e.id=t.event_id
     LEFT JOIN attendees a ON a.id=t.attendee_id
     LEFT JOIN order_items oi ON oi.id=a.order_item_id
     LEFT JOIN ticket_types tt ON tt.id=t.ticket_type_id
     WHERE t.id=$1`,
    [req.params.id]
  );
  if (!ticket) { res.status(404); throw new Error('Ticket not found'); }
  const access = await resolveAccess(req, ticket);
  if (!access.allowed) { res.status(404); throw new Error('Ticket not found'); }
  const presented = await presentTicketForClient(ticket, { includeToken: access.owner });
  // Status email nyata untuk pemilik/admin (dipakai tombol "Kirim ulang email").
  let emailDelivery = null;
  if (access.owner) {
    const delivery = await emailService.emailDeliveryStatusForTicket(ticket.id);
    if (delivery) {
      const sending = delivery.status === 'PENDING' && emailQueue.isSending(ticket.id);
      // Tabel hanya mengenal PENDING/SENT/FAILED (tanpa perubahan schema), jadi
      // "belum terkirim karena layanan email belum siap" ditampilkan sebagai
      // NOT_CONFIGURED pada API — bukan diklaim terkirim.
      const transport = emailService.smtpStatus();
      const status = sending
        ? 'SENDING'
        : (!transport.configured && delivery.status === 'PENDING'
          ? 'NOT_CONFIGURED'
          : delivery.status);
      emailDelivery = {
        recipient: delivery.recipient,
        // `SENDING` hanya dipakai saat pekerjaan benar-benar sedang berjalan;
        // status tersimpan tetap PENDING sampai transport menerima pesan.
        status,
        sending,
        attempt_count: delivery.attempt_count,
        sent_at: delivery.sent_at,
        reason: delivery.last_error || transport.reason || null,
      };
    }
  }
  res.json({
    success: true,
    ticket: presented,
    data: presented,
    email_delivery: emailDelivery,
  });
});

const verifyTicket = asyncHandler(async (req, res) => {
  const rawToken = req.body.token || req.body.ticket_code;
  if (!rawToken) { res.status(400); throw new Error('Ticket token is required'); }
  const ticket = await tokens.findTicketByRawToken(rawToken);
  if (!ticket) { res.status(404); throw new Error('Ticket not found or QR token is invalid'); }
  if (req.body.event_id && ticket.event_id !== req.body.event_id) {
    res.status(400); throw new Error('Ticket does not belong to this event');
  }
  const memberId = await assertScanPermission(ticket.event_id, req.user);
  if (ticket.status === 'used') {
    return res.status(409).json({ success: false, message: 'Ticket already used', ticket: await tokens.presentTicket(ticket) });
  }

  // D2-4 K3: verifikasi harus membuat baris check_ins (bukan hanya mengubah
  // status tiket) supaya riwayat dan audit tetap lengkap. Jalur ini memakai
  // transaksi atomik yang sama dengan POST /api/check-ins.
  const { checkIn, checkedInAt } = await commitCheckIn({ ticket, user: req.user, memberId });

  logger.info('ticket_verified', { ticketId: ticket.id, eventId: ticket.event_id });
  res.json({
    success: true,
    message: 'Ticket verified successfully',
    check_in: checkIn,
    checked_in_at: checkedInAt,
    ticket: await tokens.presentTicket({ ...ticket, status: 'used', used_at: checkedInAt }),
  });
});

/**
 * Tiket final dalam format PDF, memakai desain tiket yang dipilih Organizer
 * (kategori lebih dulu, lalu desain default event, lalu desain default sistem).
 *
 * Otorisasi memakai jalur yang sama dengan detail tiket: pemilik tiket, Admin,
 * atau pemegang token akses order untuk tiket pada order tersebut. Berbeda
 * dengan detail tiket, `order_id` tidak wajib dikirim sebagai query karena
 * order tiket sudah diketahui dari baris tiket; ini membuat tautan unduh PDF
 * dapat dipakai langsung (mis. dari halaman tiket/email).
 */
const getTicketPdf = asyncHandler(async (req, res) => {
  const ticket = await getOne(
    `SELECT t.*, oi.order_id AS order_id
       FROM tickets t
       LEFT JOIN attendees a ON a.id = t.attendee_id
       LEFT JOIN order_items oi ON oi.id = a.order_item_id
      WHERE t.id = $1`,
    [req.params.id],
  );
  if (!ticket) { res.status(404); throw new Error('Ticket not found'); }
  const access = await resolveAccess(req, ticket);
  if (!access.allowed) { res.status(404); throw new Error('Ticket not found'); }

  // Tiket lama dirapikan ID publiknya lebih dulu agar PDF yang diunduh
  // menampilkan `ETK-XXXXXX` (bukan kode 36 karakter warisan database).
  try {
    await ticketCodeService.ensurePublicTicketCode(ticket.id);
  } catch (error) {
    logger.warn('ticket_public_code_failed', { ticketId: ticket.id, error: error.message });
  }

  const full = await ticketDesignService.loadTicketForPdf(ticket.id);
  if (!full) { res.status(404); throw new Error('Ticket not found'); }
  const pdf = await ticketDesignService.buildTicketPdf(full);

  res.setHeader('Content-Type', 'application/pdf');
  // Nama file unduhan memakai format yang sama dengan lampiran email:
  // `E-TIKET Nama Peserta.pdf`.
  res.setHeader('Content-Disposition', pdfContentDisposition(full.attendee_name));
  res.status(200).send(pdf);
});

/**
 * Tautan pengiriman ulang e-ticket.
 *
 * Tombol "Kirim ulang email" memakai `force`: email benar-benar dikirim lagi
 * dengan tiket & PDF yang SAMA (tidak membuat tiket baru dan tidak mengubah
 * nomor tiket). Pengiriman otomatis di antrean tetap idempoten, dan cooldown
 * `EMAIL_RESEND_COOLDOWN_SECONDS` mencegah klik ganda men-spam peserta.
 *
 * Respons menyatakan status sebenarnya; `success` tetap true karena operasi
 * permintaan berhasil diproses, `delivered` menunjukkan hasil email nyata.
 */
const resendTicketEmail = asyncHandler(async (req, res) => {
  // `order_id` tidak ada pada tabel tickets; ambil lewat order_items agar
  // otorisasi pemegang token akses order tetap dapat ditentukan walau klien
  // tidak mengirim `order_id` (mis. tautan dari email).
  const ticket = await getOne(
    `SELECT t.*, oi.order_id AS order_id
       FROM tickets t
       LEFT JOIN attendees a ON a.id = t.attendee_id
       LEFT JOIN order_items oi ON oi.id = a.order_item_id
      WHERE t.id = $1`,
    [req.params.id],
  );
  if (!ticket) { res.status(404); throw new Error('Ticket not found'); }
  const access = await resolveAccess(req, ticket);
  if (!access.allowed) { res.status(404); throw new Error('Ticket not found'); }
  const result = await emailService.sendTicketEmail(ticket.id, { force: true });
  const delivery = result.delivery || await emailService.emailDeliveryStatusForTicket(ticket.id);
  const alreadySent = result.reason === 'already_sent';
  res.json({
    success: true,
    delivered: result.status === 'SENT',
    already_sent: alreadySent,
    delivery_status: result.status,
    reason: result.reason || delivery?.last_error || null,
    // Identitas yang benar-benar dipakai: pengirim terverifikasi/penyelenggara
    // dan alamat balasan penyelenggara (bukan email peserta).
    sender: result.sender || null,
    recipient: delivery?.recipient || null,
    attempt_count: delivery?.attempt_count ?? null,
    sent_at: delivery?.sent_at || null,
    previously_sent: result.previously_sent === true,
    delivery: delivery
      ? {
        recipient: delivery.recipient,
        status: delivery.status,
        attempt_count: delivery.attempt_count,
        sent_at: delivery.sent_at,
        last_error: delivery.last_error || null,
      }
      : null,
  });
});

module.exports = { getMyTickets, getTicketById, getTicketPdf, verifyTicket, resendTicketEmail };

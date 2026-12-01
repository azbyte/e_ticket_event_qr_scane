const test = require('node:test');
const assert = require('node:assert/strict');
const {
  buildAttendeeFormCsv,
  buildAttendeeRegistrationCsv,
} = require('../src/utils/attendeeCsv');
const registrations = require('../src/services/eventRegistrationService');

const withoutBom = (csv) => csv.replace(/^\uFEFF/, '');

test('default form exports only configured name and email fields', () => {
  const csv = buildAttendeeFormCsv(null, [
    {
      name: 'Ayu',
      email: 'ayu@example.com',
      phone: '08123456789',
      custom_fields: { legacy_field: 'Data lama' },
    },
  ]);

  assert.equal(withoutBom(csv), 'Nama lengkap,Email\r\nAyu,ayu@example.com');
});

test('configured phone remains a column and an optional missing value is blank', () => {
  const csv = buildAttendeeFormCsv(
    [
      { key: 'name', label: 'Nama Lengkap', required: true },
      { key: 'email', label: 'Email', required: true },
      { key: 'phone', label: 'Nomor Telepon', required: false },
      { key: 'nim', label: 'NIM', required: false },
    ],
    [{ name: 'Ayu', email: 'ayu@example.com' }]
  );

  assert.equal(
    withoutBom(csv),
    'Nama Lengkap,Email,Nomor Telepon,NIM\r\nAyu,ayu@example.com,,'
  );
});

test('invalid stored custom fields fail explicitly', () => {
  assert.throws(
    () =>
      buildAttendeeFormCsv(
        [
          { key: 'name', label: 'Nama', required: true },
          { key: 'email', label: 'Email', required: true },
          { key: 'nim', label: 'NIM', required: false },
        ],
        [{ name: 'Ayu', email: 'ayu@example.com', custom_fields: 'not-json' }]
      ),
    /Data custom_fields peserta tidak valid/
  );
});

test('invalid form definitions do not block access to attendee data', () => {
  const config = registrations.getAttendeeFieldDefinitions([
    { key: 'name', label: 'Nama', required: true },
    { key: 'email', label: 'Email', required: true },
    { key: 'NIM Lama', label: 'NIM', required: false },
  ]);

  assert.deepEqual(
    config.fields.map((field) => field.key),
    ['name', 'email']
  );
  assert.equal(config.errors.length, 1);
});

test('custom fields follow event configuration order and match each attendee', () => {
  const fields = [
    { key: 'name', label: 'Nama', required: true },
    { key: 'email', label: 'Email', required: true },
    { key: 'nim', label: 'NIM', required: false },
    { key: 'organization', label: 'Instansi', required: false },
    { key: 'address', label: 'Alamat', required: false },
    { key: 'university', label: 'Asal Universitas', required: false },
  ];
  const csv = buildAttendeeFormCsv(fields, [
    {
      name: 'Ayu',
      email: 'ayu@example.com',
      custom_fields: {
        organization: 'Kampus A',
        nim: '12345',
        address: 'Jl. Merdeka 1',
        university: 'Universitas A',
      },
    },
    {
      name: 'Bima',
      email: 'bima@example.com',
      custom_fields: {
        organization: 'Kampus B',
        nim: '67890',
        address: 'Jl. Merdeka 2',
        university: 'Universitas B',
      },
    },
  ]);

  assert.equal(
    withoutBom(csv),
    'Nama,Email,NIM,Instansi,Alamat,Asal Universitas\r\n' +
      'Ayu,ayu@example.com,12345,Kampus A,Jl. Merdeka 1,Universitas A\r\n' +
      'Bima,bima@example.com,67890,Kampus B,Jl. Merdeka 2,Universitas B'
  );
});

test('values and labels are escaped and formula-safe', () => {
  const csv = buildAttendeeFormCsv(
    [
      { key: 'name', label: 'Nama, Peserta', required: true },
      { key: 'email', label: 'Email', required: true },
    ],
    [{ name: '=HYPERLINK("x")', email: 'ayu@example.com' }]
  );

  assert.equal(
    withoutBom(csv),
    '"Nama, Peserta",Email\r\n"\'=HYPERLINK(""x"")",ayu@example.com'
  );
});

test('registration CSV keeps configured fields and payment timestamps in order', () => {
  const csv = buildAttendeeRegistrationCsv(
    [
      { key: 'name', label: 'Nama Lengkap', required: true },
      { key: 'email', label: 'Email', required: true },
      { key: 'nim', label: 'NIM', required: false },
    ],
    [
      {
        registration_sequence: 4,
        name: 'Ayu',
        email: 'ayu@example.com',
        custom_fields: { nim: '12345' },
        payment_started_at: '2026-11-20T03:00:00.000Z',
        paid_at: '2026-11-20T03:30:00.000Z',
        ticket_type: 'Reguler',
        ticket_price: 50000,
        payment_status: 'PAID',
        registered_at: '2026-11-20T02:55:00.000Z',
      },
      {
        registration_sequence: 5,
        name: 'Bima',
        email: 'bima@example.com',
        payment_started_at: '2026-11-20T04:00:00.000Z',
        paid_at: null,
        ticket_type: 'Reguler',
        ticket_price: 50000,
        payment_status: 'PENDING',
        registered_at: '2026-11-20T03:50:00.000Z',
      },
    ]
  );

  assert.equal(
    withoutBom(csv),
    'No,Nama Lengkap,Email,NIM,Waktu Pembayaran,Waktu Selesai Pembayaran,' +
      'Kategori Tiket,Harga Tiket,Status Pembayaran,Waktu Pendaftaran\r\n' +
      '4,Ayu,ayu@example.com,12345,2026-11-20 10:00,2026-11-20 10:30,' +
      'Reguler,50000,PAID,2026-11-20 09:55\r\n' +
      '5,Bima,bima@example.com,,2026-11-20 11:00,,Reguler,50000,PENDING,' +
      '2026-11-20 10:50'
  );
});

test('registration CSV keeps payment columns blank when timestamps are absent', () => {
  const csv = buildAttendeeRegistrationCsv(null, [
    {
      name: 'Bima',
      email: 'bima@example.com',
      ticket_type: 'Reguler',
      ticket_price: 0,
      payment_status: 'PAID',
    },
  ]);

  assert.equal(
    withoutBom(csv),
    'No,Nama lengkap,Email,Waktu Pembayaran,Waktu Selesai Pembayaran,' +
      'Kategori Tiket,Harga Tiket,Status Pembayaran,Waktu Pendaftaran\r\n' +
      '1,Bima,bima@example.com,,,Reguler,0,PAID,'
  );
});

test('registration CSV preserves stored custom answers after form changes', () => {
  const csv = buildAttendeeRegistrationCsv(
    [
      { key: 'name', label: 'Nama Lengkap', required: true },
      { key: 'email', label: 'Email', required: true },
    ],
    [
      {
        registration_sequence: 1,
        name: 'Ayu',
        email: 'ayu@example.com',
        custom_fields: { nim: '12345', instansi: 'Kampus A' },
      },
    ]
  );

  assert.equal(
    withoutBom(csv).split('\r\n')[0],
    'No,Nama Lengkap,Email,instansi,nim,Waktu Pembayaran,' +
      'Waktu Selesai Pembayaran,Kategori Tiket,Harga Tiket,' +
      'Status Pembayaran,Waktu Pendaftaran'
  );
  assert.match(withoutBom(csv), /1,Ayu,ayu@example\.com,Kampus A,12345,/);
});

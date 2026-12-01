const test = require('node:test');
const assert = require('node:assert/strict');
const { buildAttendeeFormCsv } = require('../src/utils/attendeeCsv');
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

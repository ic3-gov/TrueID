const regions = new Set("AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY AS GU MP PR VI".split(" "));
const keys = new Set(["DBB", "DBA", "DCG", "DAJ"]);

function parseDate(value) {
  if (!/^\d{8}$/.test(value ?? "")) throw Error("A required date is missing or invalid.");
  const month = Number(value.slice(0, 2));
  const day = Number(value.slice(2, 4));
  const year = Number(value.slice(4));
  const date = new Date(year, month - 1, day, 12);
  if (year < 1900 || year > 2199 || date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) {
    throw Error("A required date is invalid.");
  }
  return { year, month, day };
}

const dateKey = ({year, month, day}) => year * 10000 + month * 100 + day;

export function parseAAMVA(payload) {
  if (typeof payload !== "string") throw Error("No readable barcode data.");
  const bytes = new TextEncoder().encode(payload);
  const decoder = new TextDecoder("utf-8", { fatal: true });
  function read(offset, size) {
    if (offset < 0 || size < 0 || offset + size > bytes.length) throw Error("The barcode directory is malformed.");
    return decoder.decode(bytes.subarray(offset, offset + size));
  }
  function number(offset, size) {
    const value = read(offset, size);
    if (!/^\d+$/.test(value)) throw Error("The barcode directory is malformed.");
    return Number(value);
  }
  if (bytes.length < 21 || bytes.length > 16384 || read(0, 9) !== "@\n\x1e\rANSI ") {
    throw Error("This barcode does not have a supported AAMVA header.");
  }
  number(9, 6);
  const version = number(15, 2);
  number(17, 2);
  const count = number(19, 2);
  if (version < 4 || version > 10) throw Error("This AAMVA version needs manual review.");
  const end = 21 + count * 10;
  if (count < 1 || count > 20 || end > bytes.length) throw Error("The barcode directory is malformed.");
  const ranges = [];
  let identity = null;
  for (let i = 0; i < count; i++) {
    const cursor = 21 + i * 10;
    const kind = read(cursor, 2);
    const offset = number(cursor + 2, 4);
    const size = number(cursor + 6, 4);
    if (offset < end || size < 2 || ranges.some(([start, finish]) => start < offset + size && offset < finish)) {
      throw Error("The barcode directory is malformed.");
    }
    const subfile = read(offset, size);
    if (!subfile.startsWith(kind)) throw Error("The barcode directory is malformed.");
    ranges.push([offset, offset + size]);
    if (kind === "DL" || kind === "ID") {
      if (identity !== null) throw Error("Multiple identity subfiles need manual review.");
      identity = subfile.slice(2);
    }
  }
  if (identity === null) throw Error("No supported identity subfile was found.");
  const fields = new Map();
  for (const line of identity.split(/[\n\r\x1e]/)) {
    const key = line.slice(0, 3);
    if (!keys.has(key)) continue;
    const value = line.slice(3).trim();
    if (fields.has(key) && fields.get(key) !== value) throw Error("The barcode contains conflicting ID fields.");
    fields.set(key, value);
  }
  if (fields.get("DCG") !== "USA") throw Error("Only supported US-issued IDs can be checked.");
  const region = fields.get("DAJ");
  if (!regions.has(region)) throw Error("The barcode has an unsupported or missing address region.");
  const birth = parseDate(fields.get("DBB"));
  const expiration = parseDate(fields.get("DBA"));
  if (dateKey(expiration) <= dateKey(birth)) throw Error("The encoded dates are inconsistent.");
  return { birth, expiration, region };
}

export function evaluate(payload, minimumAge = 21, today = new Date()) {
  try {
    if (!Number.isInteger(minimumAge) || minimumAge < 18 || minimumAge > 25) throw Error("Check the minimum age setting.");
    const data = parseAAMVA(payload);
    const current = { year: today.getFullYear(), month: today.getMonth() + 1, day: today.getDate() };
    if (!Number.isFinite(dateKey(current)) || dateKey(current) < dateKey(data.birth)) throw Error("The date of birth is in the future or the device clock is invalid.");
    const age = current.year - data.birth.year - (current.month < data.birth.month || (current.month === data.birth.month && current.day < data.birth.day) ? 1 : 0);
    if (age < 0 || age > 120) throw Error("The calculated age is outside the supported range.");
    if (dateKey(data.expiration) < dateKey(current)) return { status: "expired", age, data, detail: "The encoded expiration date has passed." };
    if (age < minimumAge) return { status: "underage", age, data, detail: "The encoded birth date is below the venue’s minimum age." };
    return { status: "eligible", age, data, detail: "The encoded birth date meets the minimum age, and the encoded ID is not expired." };
  } catch (error) {
    return { status: "review", age: null, data: null, detail: error instanceof Error ? error.message : "The barcode could not be parsed." };
  }
}

export function formatDate(date) {
  return new Intl.DateTimeFormat("en-US", { month: "short", day: "numeric", year: "numeric" }).format(new Date(date.year, date.month - 1, date.day, 12));
}

"""Minimal Ruby Marshal (4.8) reader for RPG Maker XP .rxdata files.

Used by attack_anim_import.py to read Pokémon Essentials' PkmnAnimations.rxdata.
Objects become RObj(cls, attrs); user-dumped classes (Color, Tone, Table) become
RUser(cls, raw_bytes); Array subclasses become RArray (a list with .cls/.attrs).
"""
import struct


class RObj:
	def __init__(self, cls):
		self.cls = cls
		self.attrs = {}

	def __repr__(self):
		return "RObj(%s %s)" % (self.cls, list(self.attrs))

	def get(self, k, d=None):
		return self.attrs.get("@" + k, d)


class RUser:
	def __init__(self, cls, data):
		self.cls = cls
		self.data = data

	def floats(self):
		return list(struct.unpack("<%dd" % (len(self.data) // 8), self.data))

	def __repr__(self):
		return "RUser(%s %d bytes)" % (self.cls, len(self.data))


class RArray(list):
	cls = None
	attrs = None

	def get(self, k, d=None):
		return (self.attrs or {}).get("@" + k, d)


class Reader:
	def __init__(self, data):
		self.b = data
		self.p = 0
		self.syms = []
		self.objs = []

	def byte(self):
		v = self.b[self.p]
		self.p += 1
		return v

	def read(self, n):
		v = self.b[self.p:self.p + n]
		self.p += n
		return v

	def long(self):
		c = struct.unpack("b", bytes([self.byte()]))[0]
		if c == 0:
			return 0
		if 5 <= c <= 127:
			return c - 5
		if -128 <= c <= -5:
			return c + 5
		if c > 0:
			x = 0
			for i in range(c):
				x |= self.byte() << (8 * i)
			return x
		c = -c
		x = -1
		for i in range(c):
			x &= ~(0xff << (8 * i))
			x |= self.byte() << (8 * i)
		return x

	def rstr(self):
		return self.read(self.long())

	def symbol(self):
		t = chr(self.byte())
		if t == ":":
			s = self.rstr().decode("utf-8", "replace")
			self.syms.append(s)
			return s
		if t == ";":
			return self.syms[self.long()]
		raise ValueError("expected symbol, got %r at %d" % (t, self.p))

	def reg(self, o):
		self.objs.append(o)
		return o

	def load(self):
		t = chr(self.byte())
		if t == "0":
			return None
		if t == "T":
			return True
		if t == "F":
			return False
		if t == "i":
			return self.long()
		if t == ":" or t == ";":
			self.p -= 1
			return self.symbol()
		if t == "@":
			return self.objs[self.long()]
		if t == "f":
			s = self.rstr().decode()
			v = float({"inf": "inf", "-inf": "-inf", "nan": "nan"}.get(s, s))
			return self.reg(v)
		if t == "l":
			sign = chr(self.byte())
			n = self.long()
			raw = self.read(n * 2)
			v = int.from_bytes(raw, "little")
			return self.reg(-v if sign == "-" else v)
		if t == '"':
			idx = len(self.objs)
			self.objs.append(None)
			s = self.rstr()
			self.objs[idx] = s
			return s
		if t == "I":
			idx = len(self.objs)
			v = self.load()
			n = self.long()
			enc_utf8 = False
			ivars = {}
			for _ in range(n):
				k = self.symbol()
				ivars[k] = self.load()
				if k == "E" or k == "encoding":
					enc_utf8 = True
			if isinstance(v, (bytes, bytearray)):
				s = v.decode("utf-8", "replace") if enc_utf8 or True else v
				if idx < len(self.objs) and self.objs[idx] is v:
					self.objs[idx] = s
				return s
			if isinstance(v, RArray):
				v.attrs = dict(v.attrs or {}, **ivars)
			return v
		if t == "[":
			a = self.reg(RArray())
			for _ in range(self.long()):
				a.append(self.load())
			return a
		if t == "{" or t == "}":
			h = self.reg({})
			for _ in range(self.long()):
				k = self.load()
				h[k if not isinstance(k, list) else tuple(k)] = self.load()
			if t == "}":
				self.load()
			return h
		if t == "o":
			cls = self.symbol()
			o = self.reg(RObj(cls))
			for _ in range(self.long()):
				k = self.symbol()
				o.attrs[k] = self.load()
			return o
		if t == "u":
			cls = self.symbol()
			return self.reg(RUser(cls, self.rstr()))
		if t == "C":
			cls = self.symbol()
			v = self.load()
			if isinstance(v, RArray):
				v.cls = cls
			return v
		if t == "e":
			self.symbol()
			return self.load()
		if t == "S":
			cls = self.symbol()
			o = self.reg(RObj(cls))
			for _ in range(self.long()):
				k = self.symbol()
				o.attrs["@" + k] = self.load()
			return o
		if t == "U":
			cls = self.symbol()
			o = self.reg(RObj(cls))
			o.attrs["@_data"] = self.load()
			return o
		if t == "c" or t == "m" or t == "M":
			return self.reg(self.rstr().decode())
		if t == "/":
			s = self.rstr()
			self.byte()
			return self.reg(s)
		raise ValueError("unknown marshal type %r at %d" % (t, self.p - 1))


def load_file(path):
	data = open(path, "rb").read()
	assert data[:2] == b"\x04\x08", "not Marshal 4.8"
	r = Reader(data)
	r.p = 2
	return r.load()

-- ============================================================
-- VETERINARIA - SCHEMA COMPLETO PARA SUPABASE
-- Ejecutar en: Supabase Dashboard → SQL Editor → New query
-- ============================================================

-- ─────────────────────────────────────────────────────────────
-- 1. TABLA DE PERFILES (extiende auth.users de Supabase)
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.profiles (
  id          UUID        REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email       TEXT        NOT NULL,
  full_name   TEXT,
  phone       TEXT,
  avatar_url  TEXT,
  role        TEXT        NOT NULL DEFAULT 'cliente'
                          CHECK (role IN ('cliente', 'recepcionista', 'admin')),
  is_active   BOOLEAN     NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Índice en email para búsquedas rápidas
CREATE INDEX IF NOT EXISTS profiles_email_idx  ON public.profiles(email);
CREATE INDEX IF NOT EXISTS profiles_role_idx   ON public.profiles(role);

-- ─────────────────────────────────────────────────────────────
-- 2. TABLA DE MASCOTAS (clientes pueden tener mascotas)
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.pets (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id    UUID        NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  name        TEXT        NOT NULL,
  species     TEXT        NOT NULL,   -- perro, gato, ave, etc.
  breed       TEXT,
  birth_date  DATE,
  weight_kg   NUMERIC(5,2),
  photo_url   TEXT,
  notes       TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Añadir columna photo_url si ya existe la tabla sin ella
ALTER TABLE public.pets ADD COLUMN IF NOT EXISTS photo_url TEXT;

CREATE INDEX IF NOT EXISTS pets_owner_idx ON public.pets(owner_id);

-- ─────────────────────────────────────────────────────────────
-- 3. TABLA DE CITAS / APPOINTMENTS
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.appointments (
  id              UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  pet_id          UUID        NOT NULL REFERENCES public.pets(id) ON DELETE CASCADE,
  client_id       UUID        NOT NULL REFERENCES public.profiles(id),
  receptionist_id UUID        REFERENCES public.profiles(id),
  appointment_date TIMESTAMPTZ NOT NULL,
  reason          TEXT        NOT NULL,
  status          TEXT        NOT NULL DEFAULT 'pendiente'
                              CHECK (status IN ('pendiente', 'confirmada', 'cancelada', 'completada')),
  notes           TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS appointments_client_idx      ON public.appointments(client_id);
CREATE INDEX IF NOT EXISTS appointments_date_idx        ON public.appointments(appointment_date);
CREATE INDEX IF NOT EXISTS appointments_receptionist_idx ON public.appointments(receptionist_id);

-- ─────────────────────────────────────────────────────────────
-- 4. ROW LEVEL SECURITY (RLS)
-- ─────────────────────────────────────────────────────────────
ALTER TABLE public.profiles     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pets         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;

-- ── POLÍTICAS: profiles ──────────────────────────────────────

DROP POLICY IF EXISTS "profiles: select own"                 ON public.profiles;
DROP POLICY IF EXISTS "profiles: admin select all"           ON public.profiles;
DROP POLICY IF EXISTS "profiles: receptionist select clients" ON public.profiles;
DROP POLICY IF EXISTS "profiles: update own"                 ON public.profiles;
DROP POLICY IF EXISTS "profiles: admin update all"           ON public.profiles;
DROP POLICY IF EXISTS "profiles: admin insert"               ON public.profiles;

-- Cualquier usuario autenticado puede ver su propio perfil
CREATE POLICY "profiles: select own" ON public.profiles
  FOR SELECT TO authenticated USING (auth.uid() = id);

-- Admin puede ver todos los perfiles
CREATE POLICY "profiles: admin select all" ON public.profiles
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'admin'
    )
  );

-- Recepcionista puede ver perfiles de clientes
CREATE POLICY "profiles: receptionist select clients" ON public.profiles
  FOR SELECT TO authenticated
  USING (
    role = 'cliente' AND
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'recepcionista'
    )
  );

-- Usuario puede actualizar su propio perfil
CREATE POLICY "profiles: update own" ON public.profiles
  FOR UPDATE TO authenticated USING (auth.uid() = id);

-- Admin puede actualizar cualquier perfil
CREATE POLICY "profiles: admin update all" ON public.profiles
  FOR UPDATE TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'admin'
    )
  );

-- Admin puede insertar perfiles (crear recepcionistas)
CREATE POLICY "profiles: admin insert" ON public.profiles
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'admin'
    )
  );

-- ── POLÍTICAS: pets ──────────────────────────────────────────

DROP POLICY IF EXISTS "pets: owner select"    ON public.pets;
DROP POLICY IF EXISTS "pets: staff select all" ON public.pets;
DROP POLICY IF EXISTS "pets: owner insert"    ON public.pets;
DROP POLICY IF EXISTS "pets: owner update"    ON public.pets;

-- Cliente ve solo sus mascotas
CREATE POLICY "pets: owner select" ON public.pets
  FOR SELECT TO authenticated USING (owner_id = auth.uid());

-- Recepcionista y Admin pueden ver todas las mascotas
CREATE POLICY "pets: staff select all" ON public.pets
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role IN ('recepcionista', 'admin')
    )
  );

-- Cliente puede insertar sus mascotas
CREATE POLICY "pets: owner insert" ON public.pets
  FOR INSERT TO authenticated WITH CHECK (owner_id = auth.uid());

-- Cliente puede actualizar sus mascotas
CREATE POLICY "pets: owner update" ON public.pets
  FOR UPDATE TO authenticated USING (owner_id = auth.uid());

-- ── POLÍTICAS: appointments ───────────────────────────────────

DROP POLICY IF EXISTS "appointments: client select own" ON public.appointments;
DROP POLICY IF EXISTS "appointments: staff select all"  ON public.appointments;
DROP POLICY IF EXISTS "appointments: client insert"     ON public.appointments;
DROP POLICY IF EXISTS "appointments: staff update"      ON public.appointments;

-- Cliente ve sus citas
CREATE POLICY "appointments: client select own" ON public.appointments
  FOR SELECT TO authenticated USING (client_id = auth.uid());

-- Recepcionista y Admin ven todas las citas
CREATE POLICY "appointments: staff select all" ON public.appointments
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role IN ('recepcionista', 'admin')
    )
  );

-- Cliente puede crear sus citas
CREATE POLICY "appointments: client insert" ON public.appointments
  FOR INSERT TO authenticated WITH CHECK (client_id = auth.uid());

-- Recepcionista y Admin pueden actualizar citas
CREATE POLICY "appointments: staff update" ON public.appointments
  FOR UPDATE TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role IN ('recepcionista', 'admin')
    )
  );

-- ─────────────────────────────────────────────────────────────
-- 5. FUNCIÓN + TRIGGER: crear perfil automáticamente al registrarse
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, role)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
    -- Solo se permite 'cliente' desde el registro público
    -- admin/recepcionista solo se pueden crear desde el panel de admin
    'cliente'
  );
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ─────────────────────────────────────────────────────────────
-- 6. FUNCIÓN: actualizar updated_at automáticamente
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.update_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS profiles_updated_at     ON public.profiles;
DROP TRIGGER IF EXISTS pets_updated_at         ON public.pets;
DROP TRIGGER IF EXISTS appointments_updated_at ON public.appointments;

CREATE TRIGGER profiles_updated_at     BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();
CREATE TRIGGER pets_updated_at         BEFORE UPDATE ON public.pets
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();
CREATE TRIGGER appointments_updated_at BEFORE UPDATE ON public.appointments
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();

-- ─────────────────────────────────────────────────────────────
-- 7. TABLA DE PRODUCTOS
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.products (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT        NOT NULL,
  description TEXT,
  price       NUMERIC(10,2) NOT NULL,
  stock       INTEGER     NOT NULL DEFAULT 0,
  category    TEXT        NOT NULL DEFAULT 'general'
                          CHECK (category IN ('alimento','medicamento','accesorio','higiene','general')),
  image_url   TEXT,
  is_active   BOOLEAN     NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS products_category_idx ON public.products(category);

-- ─────────────────────────────────────────────────────────────
-- 8. TABLA DE VENTAS
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.sales (
  id              UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  client_id       UUID        REFERENCES public.profiles(id),
  receptionist_id UUID        REFERENCES public.profiles(id),
  total           NUMERIC(10,2) NOT NULL,
  payment_method  TEXT        NOT NULL DEFAULT 'efectivo'
                              CHECK (payment_method IN ('efectivo','tarjeta','transferencia','online')),
  channel         TEXT        NOT NULL DEFAULT 'presencial'
                              CHECK (channel IN ('presencial','online','consulta')),
  status          TEXT        NOT NULL DEFAULT 'completada'
                              CHECK (status IN ('pendiente','completada','cancelada')),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Si la tabla ya existe con el constraint antiguo, actualizarlo
ALTER TABLE public.sales DROP CONSTRAINT IF EXISTS sales_channel_check;
ALTER TABLE public.sales ADD CONSTRAINT sales_channel_check
  CHECK (channel IN ('presencial','online','consulta'));
CREATE INDEX IF NOT EXISTS sales_client_idx ON public.sales(client_id);
CREATE INDEX IF NOT EXISTS sales_created_idx ON public.sales(created_at);

CREATE TABLE IF NOT EXISTS public.sale_items (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  sale_id     UUID        NOT NULL REFERENCES public.sales(id) ON DELETE CASCADE,
  product_id  UUID        NOT NULL REFERENCES public.products(id),
  quantity    INTEGER     NOT NULL DEFAULT 1,
  unit_price  NUMERIC(10,2) NOT NULL,
  subtotal    NUMERIC(10,2) NOT NULL
);

-- ─────────────────────────────────────────────────────────────
-- 9. TABLA DE HISTORIAL CLÍNICO / REGISTROS DE SALUD
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.health_records (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  pet_id      UUID        NOT NULL REFERENCES public.pets(id) ON DELETE CASCADE,
  record_type TEXT        NOT NULL DEFAULT 'consulta'
                          CHECK (record_type IN ('consulta','vacuna','desparasitacion','cirugia','examen','otro')),
  title       TEXT        NOT NULL,
  description TEXT,
  weight_kg   NUMERIC(5,2),
  vet_name    TEXT,
  record_date DATE        NOT NULL DEFAULT CURRENT_DATE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS health_records_pet_idx ON public.health_records(pet_id);

-- ─────────────────────────────────────────────────────────────
-- 10. HORARIOS DE VETERINARIOS
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.vet_schedules (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  vet_id      UUID        NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  day_of_week INTEGER     NOT NULL CHECK (day_of_week BETWEEN 0 AND 6), -- 0=Dom, 1=Lun...
  start_time  TIME        NOT NULL,
  end_time    TIME        NOT NULL,
  is_active   BOOLEAN     NOT NULL DEFAULT TRUE
);
CREATE INDEX IF NOT EXISTS vet_schedules_vet_idx ON public.vet_schedules(vet_id);

-- ─────────────────────────────────────────────────────────────
-- 11. CARRITO DE COMPRAS (sesión)
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.cart_items (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  client_id   UUID        NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  product_id  UUID        NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  quantity    INTEGER     NOT NULL DEFAULT 1,
  added_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (client_id, product_id)
);

-- RLS para tablas nuevas
ALTER TABLE public.products       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sales          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sale_items     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.health_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vet_schedules  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cart_items     ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "products: read"          ON public.products;
DROP POLICY IF EXISTS "products: admin manage"  ON public.products;
DROP POLICY IF EXISTS "sales: client own"       ON public.sales;
DROP POLICY IF EXISTS "sales: staff all"        ON public.sales;
DROP POLICY IF EXISTS "sales: insert"           ON public.sales;
DROP POLICY IF EXISTS "sale_items: read"        ON public.sale_items;
DROP POLICY IF EXISTS "sale_items: insert"      ON public.sale_items;
DROP POLICY IF EXISTS "health: pet owner"       ON public.health_records;
DROP POLICY IF EXISTS "health: staff all"       ON public.health_records;
DROP POLICY IF EXISTS "schedules: read"         ON public.vet_schedules;
DROP POLICY IF EXISTS "schedules: admin manage" ON public.vet_schedules;
DROP POLICY IF EXISTS "cart: own"               ON public.cart_items;

-- Products: lectura pública para autenticados
CREATE POLICY "products: read" ON public.products FOR SELECT TO authenticated USING (is_active = true);
CREATE POLICY "products: admin manage" ON public.products FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));

-- Sales: cliente ve sus ventas, staff ve todo
CREATE POLICY "sales: client own" ON public.sales FOR SELECT TO authenticated USING (client_id = auth.uid());
CREATE POLICY "sales: staff all" ON public.sales FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role IN ('recepcionista','admin')));
CREATE POLICY "sales: insert" ON public.sales FOR INSERT TO authenticated WITH CHECK (true);

-- Sale items
CREATE POLICY "sale_items: read" ON public.sale_items FOR SELECT TO authenticated USING (true);
CREATE POLICY "sale_items: insert" ON public.sale_items FOR INSERT TO authenticated WITH CHECK (true);

-- Health records: dueño ve los suyos, staff ve todo
CREATE POLICY "health: pet owner" ON public.health_records FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.pets pt WHERE pt.id = pet_id AND pt.owner_id = auth.uid()));
CREATE POLICY "health: staff all" ON public.health_records FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role IN ('recepcionista','admin')));

-- Vet schedules: todos pueden ver
CREATE POLICY "schedules: read" ON public.vet_schedules FOR SELECT TO authenticated USING (true);
CREATE POLICY "schedules: admin manage" ON public.vet_schedules FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));

-- Cart: solo el dueño
CREATE POLICY "cart: own" ON public.cart_items FOR ALL TO authenticated USING (client_id = auth.uid());

-- Triggers updated_at
DROP TRIGGER IF EXISTS products_updated_at ON public.products;
CREATE TRIGGER products_updated_at BEFORE UPDATE ON public.products
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();

-- ─────────────────────────────────────────────────────────────
-- SEED PRODUCTOS DE EJEMPLO
-- ─────────────────────────────────────────────────────────────
INSERT INTO public.products (name, description, price, stock, category) VALUES
  ('Alimento Premium Perro 3kg',  'Croquetas premium para perros adultos',        28900, 50, 'alimento'),
  ('Alimento Premium Gato 1.5kg', 'Alimento húmedo para gatos adultos',           18500, 40, 'alimento'),
  ('Antipulgas Collar 8 meses',   'Collar antiparasitario de larga duración',     22000, 30, 'medicamento'),
  ('Shampoo Medicado 250ml',      'Shampoo dermatológico para mascotas',          12900, 25, 'higiene'),
  ('Juguete Kong Classic M',      'Juguete interactivo rellenable, talla M',       8900, 35, 'accesorio'),
  ('Vitaminas Omega-3 60 caps',   'Suplemento de omega para piel y pelo',         15500, 20, 'medicamento'),
  ('Cama Ortopédica Mediana',     'Cama con memoria de forma para perros',        45000, 15, 'accesorio'),
  ('Arena Sanitaria 4kg',         'Arena aglomerante sin perfume para gatos',      9800, 60, 'higiene')
ON CONFLICT DO NOTHING;

-- ─────────────────────────────────────────────────────────────
-- 12. DATOS SEMILLA (SEED)
-- ─────────────────────────────────────────────────────────────
-- ⚠️  INSTRUCCIONES para crear Admin y Recepcionista:
--
-- PASO 1: Ve a Supabase Dashboard → Authentication → Users → "Add user"
--         Crea dos usuarios con estos emails/contraseñas:
--
--   ADMIN:
--     Email:    admin@veterinaria.com
--     Password: Admin$2026!
--
--   RECEPCIONISTA:
--     Email:    recepcion@veterinaria.com
--     Password: Recep$2026!
--
-- PASO 2: Después de crearlos, ejecuta el siguiente UPDATE para
--         asignarles el rol correcto (reemplaza los UUIDs con los reales):
--
--   UPDATE public.profiles
--   SET role = 'admin'
--   WHERE email = 'admin@veterinaria.com';
--
--   UPDATE public.profiles
--   SET role = 'recepcionista'
--   WHERE email = 'recepcion@veterinaria.com';
--
-- Los clientes se registran solos desde la web y tienen rol 'cliente' por defecto.
-- ─────────────────────────────────────────────────────────────

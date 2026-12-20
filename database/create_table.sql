--
-- PostgreSQL database dump
--

\restrict h9HZTq99qQHt5cAZ2Ip9CN85NcT4zwRt3WpBZEIe0a0SdvcCbn5SymIvum4PCtP

-- Dumped from database version 18.0
-- Dumped by pg_dump version 18.0

-- Started on 2026-12-20 20:43:24

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 2 (class 3079 OID 81958)
-- Name: postgis; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA public;


--
-- TOC entry 6692 (class 0 OID 0)
-- Dependencies: 2
-- Name: EXTENSION postgis; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION postgis IS 'PostGIS geometry and geography spatial types and functions';


--
-- TOC entry 3 (class 3079 OID 83046)
-- Name: postgis_raster; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis_raster WITH SCHEMA public;


--
-- TOC entry 6693 (class 0 OID 0)
-- Dependencies: 3
-- Name: EXTENSION postgis_raster; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION postgis_raster IS 'PostGIS raster types and functions';


--
-- TOC entry 1064 (class 1255 OID 108700)
-- Name: fn_faskes_terpapar(text, double precision); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_faskes_terpapar(p_jenis text, p_ambang double precision DEFAULT 0.7) RETURNS TABLE(id integer, kecamatan text, jenis text, alamat text, nilai_indeks numeric, terpapar boolean, geom public.geometry)
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
  v_tabel text := fn_tabel_bahaya(p_jenis);
BEGIN
  IF v_tabel IS NULL THEN
    RAISE EXCEPTION 'Jenis bahaya tidak dikenal: %', p_jenis;
  END IF;
  IF p_ambang IS NULL OR p_ambang < 0 OR p_ambang > 1 THEN
    RAISE EXCEPTION 'Ambang harus antara 0 dan 1 (nilai: %)', p_ambang;
  END IF;

  RETURN QUERY EXECUTE format($q$
    SELECT f.id::integer,
           k.wadmkc::text,
           COALESCE(NULLIF(trim(f.tiprst::text), ''), NULLIF(trim(f.remark::text), ''), '-')::text,
           COALESCE(NULLIF(trim(f.rsalamat::text), ''), '-')::text,
           round(v.nilai::numeric, 3),
           COALESCE(v.nilai >= $1, false),
           f.geom
    FROM public.fasilitas_kesehatan f
    LEFT JOIN public."Batas_Kecamatan_Pacitan" k ON ST_Intersects(k.geom, f.geom)
    LEFT JOIN LATERAL (
      SELECT ST_Value(r.rast, 1, ST_Transform(f.geom, 3395)) AS nilai
      FROM public.%I r
      WHERE ST_Intersects(r.rast, ST_Transform(f.geom, 3395))
      LIMIT 1
    ) v ON true
    ORDER BY 6 DESC, 5 DESC NULLS LAST, 1
  $q$, v_tabel) USING p_ambang;
END;
$_$;


--
-- TOC entry 1070 (class 1255 OID 92315)
-- Name: fn_kecamatan_terpapar(text, text, double precision); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_kecamatan_terpapar(p_bahaya text, p_stat text, p_min double precision) RETURNS TABLE(kecamatan text, nilai double precision, geom public.geometry)
    LANGUAGE sql STABLE
    AS $$
  SELECT v.kecamatan,
         CASE WHEN p_stat = 'max' THEN v.max_idx ELSE v.mean_idx END,
         v.geom
  FROM v_bahaya_kecamatan v
  WHERE v.bahaya = p_bahaya
    AND CASE WHEN p_stat = 'max' THEN v.max_idx ELSE v.mean_idx END >= p_min
  ORDER BY 2 DESC;
$$;


--
-- TOC entry 433 (class 1255 OID 108696)
-- Name: fn_keterpaparan_permukiman(text, double precision); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_keterpaparan_permukiman(p_jenis text, p_ambang double precision DEFAULT 0.7) RETURNS TABLE(kecamatan text, luas_permukiman_ha numeric, luas_terpapar_ha numeric, persen_terpapar numeric)
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
  v_tabel text := fn_tabel_bahaya(p_jenis);
BEGIN
  IF v_tabel IS NULL THEN
    RAISE EXCEPTION 'Jenis bahaya tidak dikenal: %', p_jenis;
  END IF;
  IF p_ambang IS NULL OR p_ambang < 0 OR p_ambang > 1 THEN
    RAISE EXCEPTION 'Ambang harus antara 0 dan 1 (nilai: %)', p_ambang;
  END IF;

  RETURN QUERY EXECUTE format($q$
    WITH hot AS (
      SELECT ST_Transform((dp).geom, 32749) AS geom
      FROM (SELECT ST_DumpAsPolygons(
                     ST_MapAlgebra(rast, 1, '8BUI'::text,
                       'CASE WHEN [rast.val] >= ' || $1::text || ' THEN 1 ELSE 0 END', NULL)) AS dp
            FROM public.%I) t
      WHERE (dp).val = 1
    ),
    hotu AS (
      SELECT COALESCE(ST_Union(geom), ST_GeomFromText('POLYGON EMPTY', 32749)) AS geom FROM hot
    )
    SELECT k.wadmkc::text,
           round((ST_Area(pk.g) / 10000)::numeric, 1),
           round((ST_Area(ST_Intersection(pk.g, h.geom)) / 10000)::numeric, 1),
           round((100 * ST_Area(ST_Intersection(pk.g, h.geom)) / NULLIF(ST_Area(pk.g), 0))::numeric, 1)
    FROM public."Batas_Kecamatan_Pacitan" k
    CROSS JOIN public."Pemukiman" p
    CROSS JOIN hotu h
    CROSS JOIN LATERAL (SELECT ST_Intersection(p.geom, k.geom) AS g) pk
    ORDER BY 3 DESC, 1
  $q$, v_tabel) USING p_ambang;
END;
$_$;


--
-- TOC entry 1341 (class 1255 OID 92321)
-- Name: fn_permukiman_dalam_radius(double precision, double precision, double precision); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_permukiman_dalam_radius(p_lon double precision, p_lat double precision, p_r double precision) RETURNS TABLE(kecamatan text, luas_ha numeric, geom public.geometry)
    LANGUAGE sql STABLE
    AS $$
  WITH t AS (
    SELECT ST_Transform(ST_SetSRID(ST_MakePoint(p_lon, p_lat), 4326), 32749) AS pt
  ), parts AS (
    SELECT ST_MakeValid((ST_Dump(geom)).geom) AS g FROM "Pemukiman"
  ), clip AS (
    SELECT ST_Intersection(parts.g, ST_Buffer(t.pt, p_r)) AS g
    FROM parts, t
    WHERE ST_DWithin(parts.g, t.pt, p_r)
  )
  SELECT k.wadmkc::text,
         round((sum(ST_Area(ST_Intersection(c.g, k.geom))) / 10000)::numeric, 2),
         ST_Multi(ST_CollectionExtract(ST_Union(ST_Intersection(c.g, k.geom)), 3))
  FROM "Batas_Kecamatan_Pacitan" k
  JOIN clip c ON ST_Intersects(c.g, k.geom)
  GROUP BY k.wadmkc;
$$;


--
-- TOC entry 1061 (class 1255 OID 108698)
-- Name: fn_permukiman_radius(double precision, double precision, double precision); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_permukiman_radius(p_lon double precision, p_lat double precision, p_r double precision) RETURNS TABLE(bidang_id integer, luas_ha numeric, jarak_m numeric, geom public.geometry)
    LANGUAGE sql STABLE
    AS $$
  WITH t AS (
    SELECT ST_Transform(ST_SetSRID(ST_MakePoint(p_lon, p_lat), 4326), 32749) AS pt
  ),
  c AS (
    SELECT d.path[1] AS id,
           ST_Distance(d.geom, t.pt) AS jarak,
           ST_Intersection(d.geom, ST_Buffer(t.pt, p_r)) AS klip
    FROM public."Pemukiman" p
    CROSS JOIN t
    CROSS JOIN LATERAL ST_Dump(p.geom) d
    WHERE p_r > 0 AND ST_DWithin(d.geom, t.pt, p_r)
  )
  SELECT id::integer,
         round((ST_Area(klip) / 10000)::numeric, 2),
         round(jarak::numeric, 0),
         ST_Multi(ST_CollectionExtract(klip, 3))::geometry(MultiPolygon, 32749)
  FROM c
  WHERE ST_Area(klip) > 0
  ORDER BY jarak, id;
$$;


--
-- TOC entry 507 (class 1255 OID 108695)
-- Name: fn_prefiks_analisis(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_prefiks_analisis(p_jenis text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT CASE p_jenis
    WHEN 'Kekeringan'     THEN 'drought'
    WHEN 'Gempa Bumi'     THEN 'earthquake'
    WHEN 'Cuaca Ekstrem'  THEN 'weather'
    WHEN 'Banjir Bandang' THEN 'flashflood'
    WHEN 'Banjir'         THEN 'flood'
    WHEN 'Tanah Longsor'  THEN 'landslide'
    WHEN 'Tsunami'        THEN 'tsunami'
    WHEN 'Multibencana'   THEN 'multi'
  END;
$$;


--
-- TOC entry 800 (class 1255 OID 108699)
-- Name: fn_ringkasan_kecamatan(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_ringkasan_kecamatan(p_jenis text) RETURNS TABLE(kecamatan text, indeks_rata2 numeric, indeks_maks numeric, peringkat integer)
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
  v_pre text := fn_prefiks_analisis(p_jenis);
BEGIN
  IF v_pre IS NULL THEN
    RAISE EXCEPTION 'Jenis bahaya tidak dikenal: %', p_jenis;
  END IF;

  RETURN QUERY EXECUTE format($q$
    SELECT wadmkc::text,
           round(%1$I::numeric, 3),
           round(%2$I::numeric, 3),
           (RANK() OVER (ORDER BY %1$I DESC NULLS LAST))::integer
    FROM public.analisis_multibencana
    ORDER BY 4, 1
  $q$, v_pre || '_mean', v_pre || '_max');
END;
$_$;


--
-- TOC entry 280 (class 1255 OID 108694)
-- Name: fn_tabel_bahaya(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_tabel_bahaya(p_jenis text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT CASE p_jenis
    WHEN 'Kekeringan'     THEN 'hazard_drought'
    WHEN 'Gempa Bumi'     THEN 'hazard_earthquake'
    WHEN 'Cuaca Ekstrem'  THEN 'hazard_extreme_weather'
    WHEN 'Banjir Bandang' THEN 'hazard_flash_flood'
    WHEN 'Banjir'         THEN 'hazard_flood'
    WHEN 'Tanah Longsor'  THEN 'hazard_landslide'
    WHEN 'Tsunami'        THEN 'hazard_tsunami'
  END;
$$;


--
-- TOC entry 584 (class 1255 OID 108697)
-- Name: fn_zona_terpapar(text, double precision, double precision); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_zona_terpapar(p_jenis text, p_ambang double precision DEFAULT 0.7, p_simplifikasi double precision DEFAULT 10) RETURNS TABLE(kecamatan text, geom public.geometry)
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
  v_tabel text := fn_tabel_bahaya(p_jenis);
BEGIN
  IF v_tabel IS NULL THEN
    RAISE EXCEPTION 'Jenis bahaya tidak dikenal: %', p_jenis;
  END IF;
  IF p_ambang IS NULL OR p_ambang < 0 OR p_ambang > 1 THEN
    RAISE EXCEPTION 'Ambang harus antara 0 dan 1 (nilai: %)', p_ambang;
  END IF;

  RETURN QUERY EXECUTE format($q$
    WITH hot AS (
      SELECT ST_Transform((dp).geom, 32749) AS geom
      FROM (SELECT ST_DumpAsPolygons(
                     ST_MapAlgebra(rast, 1, '8BUI'::text,
                       'CASE WHEN [rast.val] >= ' || $1::text || ' THEN 1 ELSE 0 END', NULL)) AS dp
            FROM public.%I) t
      WHERE (dp).val = 1
    ),
    hotu AS (SELECT ST_Union(geom) AS geom FROM hot)
    SELECT k.wadmkc::text,
           ST_Multi(ST_CollectionExtract(
             ST_SimplifyPreserveTopology(ST_Intersection(ST_Intersection(p.geom, k.geom), h.geom), $2), 3))
    FROM public."Batas_Kecamatan_Pacitan" k
    CROSS JOIN public."Pemukiman" p
    CROSS JOIN hotu h
    WHERE h.geom IS NOT NULL
      AND ST_Area(ST_Intersection(ST_Intersection(p.geom, k.geom), h.geom)) > 0
    ORDER BY 1
  $q$, v_tabel) USING p_ambang, p_simplifikasi;
END;
$_$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- TOC entry 238 (class 1259 OID 83607)
-- Name: Batas_Kecamatan_Pacitan; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Batas_Kecamatan_Pacitan" (
    objectid integer NOT NULL,
    geom public.geometry(MultiPolygon,32749),
    namobj character varying(250),
    fcode character varying(50),
    remark character varying(250),
    metadata character varying(50),
    srs_id character varying(50),
    kdbbps character varying(50),
    kdcbps character varying(50),
    kdcpum character varying(50),
    kdebps character varying(50),
    kdepum character varying(50),
    kdpbps character varying(50),
    kdpkab character varying(50),
    kdppum character varying(50),
    luaswh numeric,
    tipadm bigint,
    wadmkc character varying(50),
    wadmkd character varying(50),
    wadmkk character varying(50),
    wadmpr character varying(50),
    wiadkc character varying(50),
    wiadkk character varying(50),
    wiadpr character varying(50),
    wiadkd character varying(50),
    uupp character varying(150),
    shape_leng numeric,
    shape_area numeric
);


--
-- TOC entry 239 (class 1259 OID 83613)
-- Name: Batas_Kecamatan_Pacitan_objectid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public."Batas_Kecamatan_Pacitan_objectid_seq"
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6694 (class 0 OID 0)
-- Dependencies: 239
-- Name: Batas_Kecamatan_Pacitan_objectid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public."Batas_Kecamatan_Pacitan_objectid_seq" OWNED BY public."Batas_Kecamatan_Pacitan".objectid;


--
-- TOC entry 240 (class 1259 OID 83614)
-- Name: KabupatenPacitan; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."KabupatenPacitan" (
    objectid integer NOT NULL,
    geom public.geometry(MultiPolygon,32749),
    namobj character varying(250),
    fcode character varying(50),
    remark character varying(250),
    metadata character varying(50),
    srs_id character varying(50),
    kdbbps character varying(50),
    kdcbps character varying(50),
    kdcpum character varying(50),
    kdebps character varying(50),
    kdepum character varying(50),
    kdpbps character varying(50),
    kdpkab character varying(50),
    kdppum character varying(50),
    luaswh numeric,
    tipadm bigint,
    wadmkc character varying(50),
    wadmkd character varying(50),
    wadmkk character varying(50),
    wadmpr character varying(50),
    wiadkc character varying(50),
    wiadkk character varying(50),
    wiadpr character varying(50),
    wiadkd character varying(254),
    shape_leng numeric,
    shape_area numeric
);


--
-- TOC entry 241 (class 1259 OID 83620)
-- Name: KabupatenPacitan_objectid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public."KabupatenPacitan_objectid_seq"
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6695 (class 0 OID 0)
-- Dependencies: 241
-- Name: KabupatenPacitan_objectid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public."KabupatenPacitan_objectid_seq" OWNED BY public."KabupatenPacitan".objectid;


--
-- TOC entry 259 (class 1259 OID 83937)
-- Name: Pemukiman; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."Pemukiman" (
    id integer NOT NULL,
    geom public.geometry(MultiPolygon,32749),
    objectid numeric,
    namobj character varying(250),
    fcode character varying(50),
    remark character varying(250),
    metadata character varying(50),
    srs_id character varying(50),
    kdbbps character varying(50),
    kdcbps character varying(50),
    kdcpum character varying(50),
    kdebps character varying(50),
    kdepum character varying(50),
    kdpbps character varying(50),
    kdpkab character varying(50),
    kdppum character varying(50),
    luaswh numeric,
    tipadm bigint,
    wadmkc character varying(50),
    wadmkd character varying(50),
    wadmkk character varying(50),
    wadmpr character varying(50),
    wiadkc character varying(50),
    wiadkk character varying(50),
    wiadpr character varying(50),
    wiadkd character varying(254),
    shape_leng numeric,
    shape_area numeric
);


--
-- TOC entry 258 (class 1259 OID 83936)
-- Name: Pemukiman_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public."Pemukiman_id_seq"
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6696 (class 0 OID 0)
-- Dependencies: 258
-- Name: Pemukiman_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public."Pemukiman_id_seq" OWNED BY public."Pemukiman".id;


--
-- TOC entry 263 (class 1259 OID 100503)
-- Name: fasilitas_kesehatan; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fasilitas_kesehatan (
    id integer CONSTRAINT "RumahSakit_id_not_null" NOT NULL,
    geom public.geometry(Point,32749),
    objectid numeric,
    namobj character varying(250),
    fcode character varying(50),
    remark character varying(250),
    metadata character varying(50),
    srs_id character varying(50),
    jplyrs bigint,
    rsalamat character varying(50),
    tiprst bigint
);


--
-- TOC entry 262 (class 1259 OID 100502)
-- Name: RumahSakit_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public."RumahSakit_id_seq"
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6697 (class 0 OID 0)
-- Dependencies: 262
-- Name: RumahSakit_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public."RumahSakit_id_seq" OWNED BY public.fasilitas_kesehatan.id;


--
-- TOC entry 242 (class 1259 OID 83621)
-- Name: analisis_multibencana; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.analisis_multibencana (
    id integer NOT NULL,
    geom public.geometry(MultiPolygon,32749),
    objectid numeric,
    namobj character varying(250),
    fcode character varying(50),
    remark character varying(250),
    metadata character varying(50),
    srs_id character varying(50),
    kdbbps character varying(50),
    kdcbps character varying(50),
    kdcpum character varying(50),
    kdebps character varying(50),
    kdepum character varying(50),
    kdpbps character varying(50),
    kdpkab character varying(50),
    kdppum character varying(50),
    luaswh numeric,
    tipadm bigint,
    wadmkc character varying(50),
    wadmkd character varying(50),
    wadmkk character varying(50),
    wadmpr character varying(50),
    wiadkc character varying(50),
    wiadkk character varying(50),
    wiadpr character varying(50),
    wiadkd character varying(50),
    uupp character varying(150),
    shape_leng numeric,
    shape_area numeric,
    drought_count double precision,
    drought_mean double precision,
    drought_min double precision,
    drought_max double precision,
    earthquake_count double precision,
    earthquake_mean double precision,
    earthquake_min double precision,
    earthquake_max double precision,
    weather_count double precision,
    weather_mean double precision,
    weather_min double precision,
    weather_max double precision,
    flashflood_count double precision,
    flashflood_mean double precision,
    flashflood_min double precision,
    flashflood_max double precision,
    flood_count double precision,
    flood_mean double precision,
    flood_min double precision,
    flood_max double precision,
    multi_count double precision,
    multi_mean double precision,
    multi_min double precision,
    multi_max double precision,
    tsunami_count double precision,
    tsunami_mean double precision,
    tsunami_min double precision,
    tsunami_max double precision,
    landslide_count double precision,
    landslide_mean double precision,
    landslide_min double precision,
    landslide_max double precision
);


--
-- TOC entry 243 (class 1259 OID 83627)
-- Name: analisis_multibencana_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.analisis_multibencana_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6698 (class 0 OID 0)
-- Dependencies: 243
-- Name: analisis_multibencana_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.analisis_multibencana_id_seq OWNED BY public.analisis_multibencana.id;


--
-- TOC entry 264 (class 1259 OID 108701)
-- Name: dataset_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dataset_metadata (
    dataset_id character varying(10) NOT NULL,
    judul text CONSTRAINT dataset_metadata_judul_not_null1 NOT NULL,
    abstrak text,
    kata_kunci text,
    nama_tabel text,
    jumlah_fitur integer,
    tipe_geometri character varying(20),
    skala_resolusi text,
    kualitas_catatan text,
    produsen text NOT NULL,
    tahun_data smallint,
    periode_pembaruan text,
    crs_epsg integer,
    format_distribusi text,
    lisensi text NOT NULL,
    atribusi text,
    batasan_penggunaan text,
    layanan_wms text,
    layanan_wfs text,
    kontak text,
    tanggal_rilis date
);


--
-- TOC entry 244 (class 1259 OID 83628)
-- Name: hazard_drought; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hazard_drought (
    rid integer NOT NULL,
    rast public.raster,
    CONSTRAINT enforce_height_rast CHECK ((public.st_height(rast) = ANY (ARRAY[100, 13]))),
    CONSTRAINT enforce_nodata_values_rast CHECK ((public._raster_constraint_nodata_values(rast) = '{-9999.0000000000}'::numeric[])),
    CONSTRAINT enforce_num_bands_rast CHECK ((public.st_numbands(rast) = 1)),
    CONSTRAINT enforce_out_db_rast CHECK ((public._raster_constraint_out_db(rast) = '{f}'::boolean[])),
    CONSTRAINT enforce_pixel_types_rast CHECK ((public._raster_constraint_pixel_types(rast) = '{32BF}'::text[])),
    CONSTRAINT enforce_same_alignment_rast CHECK (public.st_samealignment(rast, '0100000000000000000000594000000000000059C000000000809567410000000028CC2AC100000000000000000000000000000000430D000001000100'::public.raster)),
    CONSTRAINT enforce_scalex_rast CHECK ((round((public.st_scalex(rast))::numeric, 10) = round((100)::numeric, 10))),
    CONSTRAINT enforce_scaley_rast CHECK ((round((public.st_scaley(rast))::numeric, 10) = round((- (100)::numeric), 10))),
    CONSTRAINT enforce_srid_rast CHECK ((public.st_srid(rast) = 3395)),
    CONSTRAINT enforce_width_rast CHECK ((public.st_width(rast) = ANY (ARRAY[100, 92])))
);


--
-- TOC entry 245 (class 1259 OID 83644)
-- Name: hazard_drought_rid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.hazard_drought_rid_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6699 (class 0 OID 0)
-- Dependencies: 245
-- Name: hazard_drought_rid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.hazard_drought_rid_seq OWNED BY public.hazard_drought.rid;


--
-- TOC entry 246 (class 1259 OID 83645)
-- Name: hazard_earthquake; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hazard_earthquake (
    rid integer NOT NULL,
    rast public.raster,
    CONSTRAINT enforce_height_rast CHECK ((public.st_height(rast) = ANY (ARRAY[100, 13]))),
    CONSTRAINT enforce_nodata_values_rast CHECK ((public._raster_constraint_nodata_values(rast) = '{-9999.0000000000}'::numeric[])),
    CONSTRAINT enforce_num_bands_rast CHECK ((public.st_numbands(rast) = 1)),
    CONSTRAINT enforce_out_db_rast CHECK ((public._raster_constraint_out_db(rast) = '{f}'::boolean[])),
    CONSTRAINT enforce_pixel_types_rast CHECK ((public._raster_constraint_pixel_types(rast) = '{32BF}'::text[])),
    CONSTRAINT enforce_same_alignment_rast CHECK (public.st_samealignment(rast, '0100000000000000000000594000000000000059C000000000809567410000000028CC2AC100000000000000000000000000000000430D000001000100'::public.raster)),
    CONSTRAINT enforce_scalex_rast CHECK ((round((public.st_scalex(rast))::numeric, 10) = round((100)::numeric, 10))),
    CONSTRAINT enforce_scaley_rast CHECK ((round((public.st_scaley(rast))::numeric, 10) = round((- (100)::numeric), 10))),
    CONSTRAINT enforce_srid_rast CHECK ((public.st_srid(rast) = 3395)),
    CONSTRAINT enforce_width_rast CHECK ((public.st_width(rast) = ANY (ARRAY[100, 92])))
);


--
-- TOC entry 247 (class 1259 OID 83661)
-- Name: hazard_earthquake_rid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.hazard_earthquake_rid_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6700 (class 0 OID 0)
-- Dependencies: 247
-- Name: hazard_earthquake_rid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.hazard_earthquake_rid_seq OWNED BY public.hazard_earthquake.rid;


--
-- TOC entry 248 (class 1259 OID 83662)
-- Name: hazard_extreme_weather; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hazard_extreme_weather (
    rid integer NOT NULL,
    rast public.raster,
    CONSTRAINT enforce_height_rast CHECK ((public.st_height(rast) = ANY (ARRAY[100, 13]))),
    CONSTRAINT enforce_nodata_values_rast CHECK ((public._raster_constraint_nodata_values(rast) = '{-9999.0000000000}'::numeric[])),
    CONSTRAINT enforce_num_bands_rast CHECK ((public.st_numbands(rast) = 1)),
    CONSTRAINT enforce_out_db_rast CHECK ((public._raster_constraint_out_db(rast) = '{f}'::boolean[])),
    CONSTRAINT enforce_pixel_types_rast CHECK ((public._raster_constraint_pixel_types(rast) = '{32BF}'::text[])),
    CONSTRAINT enforce_same_alignment_rast CHECK (public.st_samealignment(rast, '0100000000000000000000594000000000000059C000000000BC8B674100000000481A2BC100000000000000000000000000000000430D000001000100'::public.raster)),
    CONSTRAINT enforce_scalex_rast CHECK ((round((public.st_scalex(rast))::numeric, 10) = round((100)::numeric, 10))),
    CONSTRAINT enforce_scaley_rast CHECK ((round((public.st_scaley(rast))::numeric, 10) = round((- (100)::numeric), 10))),
    CONSTRAINT enforce_srid_rast CHECK ((public.st_srid(rast) = 3395)),
    CONSTRAINT enforce_width_rast CHECK ((public.st_width(rast) = ANY (ARRAY[100, 92])))
);


--
-- TOC entry 249 (class 1259 OID 83678)
-- Name: hazard_extreme_weather_rid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.hazard_extreme_weather_rid_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6701 (class 0 OID 0)
-- Dependencies: 249
-- Name: hazard_extreme_weather_rid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.hazard_extreme_weather_rid_seq OWNED BY public.hazard_extreme_weather.rid;


--
-- TOC entry 250 (class 1259 OID 83679)
-- Name: hazard_flash_flood; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hazard_flash_flood (
    rid integer NOT NULL,
    rast public.raster,
    CONSTRAINT enforce_height_rast CHECK ((public.st_height(rast) = ANY (ARRAY[100, 13]))),
    CONSTRAINT enforce_nodata_values_rast CHECK ((public._raster_constraint_nodata_values(rast) = '{-9999.0000000000}'::numeric[])),
    CONSTRAINT enforce_num_bands_rast CHECK ((public.st_numbands(rast) = 1)),
    CONSTRAINT enforce_out_db_rast CHECK ((public._raster_constraint_out_db(rast) = '{f}'::boolean[])),
    CONSTRAINT enforce_pixel_types_rast CHECK ((public._raster_constraint_pixel_types(rast) = '{32BF}'::text[])),
    CONSTRAINT enforce_same_alignment_rast CHECK (public.st_samealignment(rast, '0100000000000000000000594000000000000059C000000000809567410000000028CC2AC100000000000000000000000000000000430D000001000100'::public.raster)),
    CONSTRAINT enforce_scalex_rast CHECK ((round((public.st_scalex(rast))::numeric, 10) = round((100)::numeric, 10))),
    CONSTRAINT enforce_scaley_rast CHECK ((round((public.st_scaley(rast))::numeric, 10) = round((- (100)::numeric), 10))),
    CONSTRAINT enforce_srid_rast CHECK ((public.st_srid(rast) = 3395)),
    CONSTRAINT enforce_width_rast CHECK ((public.st_width(rast) = ANY (ARRAY[100, 92])))
);


--
-- TOC entry 251 (class 1259 OID 83695)
-- Name: hazard_flash_flood_rid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.hazard_flash_flood_rid_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6702 (class 0 OID 0)
-- Dependencies: 251
-- Name: hazard_flash_flood_rid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.hazard_flash_flood_rid_seq OWNED BY public.hazard_flash_flood.rid;


--
-- TOC entry 252 (class 1259 OID 83696)
-- Name: hazard_flood; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hazard_flood (
    rid integer NOT NULL,
    rast public.raster,
    CONSTRAINT enforce_height_rast CHECK ((public.st_height(rast) = ANY (ARRAY[100, 13]))),
    CONSTRAINT enforce_nodata_values_rast CHECK ((public._raster_constraint_nodata_values(rast) = '{-9999.0000000000}'::numeric[])),
    CONSTRAINT enforce_num_bands_rast CHECK ((public.st_numbands(rast) = 1)),
    CONSTRAINT enforce_out_db_rast CHECK ((public._raster_constraint_out_db(rast) = '{f}'::boolean[])),
    CONSTRAINT enforce_pixel_types_rast CHECK ((public._raster_constraint_pixel_types(rast) = '{32BF}'::text[])),
    CONSTRAINT enforce_same_alignment_rast CHECK (public.st_samealignment(rast, '0100000000000000000000594000000000000059C0000000008095674100000000481A2BC100000000000000000000000000000000430D000001000100'::public.raster)),
    CONSTRAINT enforce_scalex_rast CHECK ((round((public.st_scalex(rast))::numeric, 10) = round((100)::numeric, 10))),
    CONSTRAINT enforce_scaley_rast CHECK ((round((public.st_scaley(rast))::numeric, 10) = round((- (100)::numeric), 10))),
    CONSTRAINT enforce_srid_rast CHECK ((public.st_srid(rast) = 3395)),
    CONSTRAINT enforce_width_rast CHECK ((public.st_width(rast) = ANY (ARRAY[100, 92])))
);


--
-- TOC entry 253 (class 1259 OID 83712)
-- Name: hazard_flood_rid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.hazard_flood_rid_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6703 (class 0 OID 0)
-- Dependencies: 253
-- Name: hazard_flood_rid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.hazard_flood_rid_seq OWNED BY public.hazard_flood.rid;


--
-- TOC entry 254 (class 1259 OID 83713)
-- Name: hazard_landslide; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hazard_landslide (
    rid integer NOT NULL,
    rast public.raster,
    CONSTRAINT enforce_height_rast CHECK ((public.st_height(rast) = ANY (ARRAY[100, 13]))),
    CONSTRAINT enforce_nodata_values_rast CHECK ((public._raster_constraint_nodata_values(rast) = '{-9999.0000000000}'::numeric[])),
    CONSTRAINT enforce_num_bands_rast CHECK ((public.st_numbands(rast) = 1)),
    CONSTRAINT enforce_out_db_rast CHECK ((public._raster_constraint_out_db(rast) = '{f}'::boolean[])),
    CONSTRAINT enforce_pixel_types_rast CHECK ((public._raster_constraint_pixel_types(rast) = '{32BF}'::text[])),
    CONSTRAINT enforce_same_alignment_rast CHECK (public.st_samealignment(rast, '0100000000000000000000594000000000000059C000000000809567410000000028CC2AC100000000000000000000000000000000430D000001000100'::public.raster)),
    CONSTRAINT enforce_scalex_rast CHECK ((round((public.st_scalex(rast))::numeric, 10) = round((100)::numeric, 10))),
    CONSTRAINT enforce_scaley_rast CHECK ((round((public.st_scaley(rast))::numeric, 10) = round((- (100)::numeric), 10))),
    CONSTRAINT enforce_srid_rast CHECK ((public.st_srid(rast) = 3395)),
    CONSTRAINT enforce_width_rast CHECK ((public.st_width(rast) = ANY (ARRAY[100, 92])))
);


--
-- TOC entry 255 (class 1259 OID 83729)
-- Name: hazard_landslide_rid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.hazard_landslide_rid_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6704 (class 0 OID 0)
-- Dependencies: 255
-- Name: hazard_landslide_rid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.hazard_landslide_rid_seq OWNED BY public.hazard_landslide.rid;


--
-- TOC entry 256 (class 1259 OID 83730)
-- Name: hazard_tsunami; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hazard_tsunami (
    rid integer NOT NULL,
    rast public.raster,
    CONSTRAINT enforce_height_rast CHECK ((public.st_height(rast) = ANY (ARRAY[100, 13]))),
    CONSTRAINT enforce_nodata_values_rast CHECK ((public._raster_constraint_nodata_values(rast) = '{-9999.0000000000}'::numeric[])),
    CONSTRAINT enforce_num_bands_rast CHECK ((public.st_numbands(rast) = 1)),
    CONSTRAINT enforce_out_db_rast CHECK ((public._raster_constraint_out_db(rast) = '{f}'::boolean[])),
    CONSTRAINT enforce_pixel_types_rast CHECK ((public._raster_constraint_pixel_types(rast) = '{32BF}'::text[])),
    CONSTRAINT enforce_same_alignment_rast CHECK (public.st_samealignment(rast, '0100000000000000000000594000000000000059C000000000809567410000000088B62BC100000000000000000000000000000000430D000001000100'::public.raster)),
    CONSTRAINT enforce_scalex_rast CHECK ((round((public.st_scalex(rast))::numeric, 10) = round((100)::numeric, 10))),
    CONSTRAINT enforce_scaley_rast CHECK ((round((public.st_scaley(rast))::numeric, 10) = round((- (100)::numeric), 10))),
    CONSTRAINT enforce_srid_rast CHECK ((public.st_srid(rast) = 3395)),
    CONSTRAINT enforce_width_rast CHECK ((public.st_width(rast) = ANY (ARRAY[100, 92])))
);


--
-- TOC entry 257 (class 1259 OID 83746)
-- Name: hazard_tsunami_rid_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.hazard_tsunami_rid_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 6705 (class 0 OID 0)
-- Dependencies: 257
-- Name: hazard_tsunami_rid_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.hazard_tsunami_rid_seq OWNED BY public.hazard_tsunami.rid;


--
-- TOC entry 260 (class 1259 OID 92310)
-- Name: v_bahaya_kecamatan; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_bahaya_kecamatan AS
 SELECT (a.wadmkc)::text AS kecamatan,
    v.bahaya,
    v.mean_idx,
    v.max_idx,
    a.geom
   FROM (public.analisis_multibencana a
     CROSS JOIN LATERAL ( VALUES ('drought'::text,a.drought_mean,a.drought_max), ('earthquake'::text,a.earthquake_mean,a.earthquake_max), ('weather'::text,a.weather_mean,a.weather_max), ('flashflood'::text,a.flashflood_mean,a.flashflood_max), ('flood'::text,a.flood_mean,a.flood_max), ('landslide'::text,a.landslide_mean,a.landslide_max), ('tsunami'::text,a.tsunami_mean,a.tsunami_max), ('multi'::text,a.multi_mean,a.multi_max)) v(bahaya, mean_idx, max_idx));


--
-- TOC entry 261 (class 1259 OID 92316)
-- Name: v_ringkasan_kecamatan; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_ringkasan_kecamatan AS
 WITH parts AS (
         SELECT public.st_makevalid((public.st_dump("Pemukiman".geom)).geom) AS g
           FROM public."Pemukiman"
        ), pk AS (
         SELECT k.wadmkc,
            sum(public.st_area(public.st_intersection(p.g, k.geom))) AS luas
           FROM (public."Batas_Kecamatan_Pacitan" k
             JOIN parts p ON (public.st_intersects(p.g, k.geom)))
          GROUP BY k.wadmkc
        )
 SELECT (a.wadmkc)::text AS kecamatan,
    round(((public.st_area(a.geom) / (10000)::double precision))::numeric, 1) AS luas_kec_ha,
    round(((COALESCE(pk.luas, (0)::double precision) / (10000)::double precision))::numeric, 1) AS luas_permukiman_ha,
    round(((((100)::double precision * COALESCE(pk.luas, (0)::double precision)) / public.st_area(a.geom)))::numeric, 2) AS persen_permukiman,
    round((a.multi_mean)::numeric, 3) AS indeks_multibencana
   FROM (public.analisis_multibencana a
     LEFT JOIN pk ON (((pk.wadmkc)::text = (a.wadmkc)::text)))
  ORDER BY (a.wadmkc)::text;


--
-- TOC entry 6401 (class 2604 OID 83747)
-- Name: Batas_Kecamatan_Pacitan objectid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Batas_Kecamatan_Pacitan" ALTER COLUMN objectid SET DEFAULT nextval('public."Batas_Kecamatan_Pacitan_objectid_seq"'::regclass);


--
-- TOC entry 6402 (class 2604 OID 83748)
-- Name: KabupatenPacitan objectid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."KabupatenPacitan" ALTER COLUMN objectid SET DEFAULT nextval('public."KabupatenPacitan_objectid_seq"'::regclass);


--
-- TOC entry 6411 (class 2604 OID 83940)
-- Name: Pemukiman id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Pemukiman" ALTER COLUMN id SET DEFAULT nextval('public."Pemukiman_id_seq"'::regclass);


--
-- TOC entry 6403 (class 2604 OID 83749)
-- Name: analisis_multibencana id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.analisis_multibencana ALTER COLUMN id SET DEFAULT nextval('public.analisis_multibencana_id_seq'::regclass);


--
-- TOC entry 6412 (class 2604 OID 100506)
-- Name: fasilitas_kesehatan id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fasilitas_kesehatan ALTER COLUMN id SET DEFAULT nextval('public."RumahSakit_id_seq"'::regclass);


--
-- TOC entry 6404 (class 2604 OID 83750)
-- Name: hazard_drought rid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_drought ALTER COLUMN rid SET DEFAULT nextval('public.hazard_drought_rid_seq'::regclass);


--
-- TOC entry 6405 (class 2604 OID 83751)
-- Name: hazard_earthquake rid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_earthquake ALTER COLUMN rid SET DEFAULT nextval('public.hazard_earthquake_rid_seq'::regclass);


--
-- TOC entry 6406 (class 2604 OID 83752)
-- Name: hazard_extreme_weather rid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_extreme_weather ALTER COLUMN rid SET DEFAULT nextval('public.hazard_extreme_weather_rid_seq'::regclass);


--
-- TOC entry 6407 (class 2604 OID 83753)
-- Name: hazard_flash_flood rid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_flash_flood ALTER COLUMN rid SET DEFAULT nextval('public.hazard_flash_flood_rid_seq'::regclass);


--
-- TOC entry 6408 (class 2604 OID 83754)
-- Name: hazard_flood rid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_flood ALTER COLUMN rid SET DEFAULT nextval('public.hazard_flood_rid_seq'::regclass);


--
-- TOC entry 6409 (class 2604 OID 83755)
-- Name: hazard_landslide rid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_landslide ALTER COLUMN rid SET DEFAULT nextval('public.hazard_landslide_rid_seq'::regclass);


--
-- TOC entry 6410 (class 2604 OID 83756)
-- Name: hazard_tsunami rid; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_tsunami ALTER COLUMN rid SET DEFAULT nextval('public.hazard_tsunami_rid_seq'::regclass);


--
-- TOC entry 6494 (class 2606 OID 83892)
-- Name: Batas_Kecamatan_Pacitan Batas_Kecamatan_Pacitan_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Batas_Kecamatan_Pacitan"
    ADD CONSTRAINT "Batas_Kecamatan_Pacitan_pkey" PRIMARY KEY (objectid);


--
-- TOC entry 6497 (class 2606 OID 83894)
-- Name: KabupatenPacitan KabupatenPacitan_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."KabupatenPacitan"
    ADD CONSTRAINT "KabupatenPacitan_pkey" PRIMARY KEY (objectid);


--
-- TOC entry 6524 (class 2606 OID 83943)
-- Name: Pemukiman Pemukiman_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."Pemukiman"
    ADD CONSTRAINT "Pemukiman_pkey" PRIMARY KEY (id);


--
-- TOC entry 6527 (class 2606 OID 100509)
-- Name: fasilitas_kesehatan RumahSakit_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fasilitas_kesehatan
    ADD CONSTRAINT "RumahSakit_pkey" PRIMARY KEY (id);


--
-- TOC entry 6500 (class 2606 OID 83896)
-- Name: analisis_multibencana analisis_multibencana_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.analisis_multibencana
    ADD CONSTRAINT analisis_multibencana_pkey PRIMARY KEY (id);


--
-- TOC entry 6530 (class 2606 OID 108711)
-- Name: dataset_metadata dataset_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dataset_metadata
    ADD CONSTRAINT dataset_metadata_pkey PRIMARY KEY (dataset_id);


--
-- TOC entry 6415 (class 2606 OID 83987)
-- Name: hazard_drought enforce_max_extent_rast; Type: CHECK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE public.hazard_drought
    ADD CONSTRAINT enforce_max_extent_rast CHECK ((public.st_envelope(rast) OPERATOR(public.@) '0103000020430D0000010000000500000000000000BC8B674100000000D00E2CC100000000BC8B67410000000028CC2AC100000000A4A867410000000028CC2AC100000000A4A8674100000000D00E2CC100000000BC8B674100000000D00E2CC1'::public.geometry)) NOT VALID;


--
-- TOC entry 6426 (class 2606 OID 84019)
-- Name: hazard_earthquake enforce_max_extent_rast; Type: CHECK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE public.hazard_earthquake
    ADD CONSTRAINT enforce_max_extent_rast CHECK ((public.st_envelope(rast) OPERATOR(public.@) '0103000020430D0000010000000500000000000000BC8B674100000000D00E2CC100000000BC8B67410000000028CC2AC100000000A4A867410000000028CC2AC100000000A4A8674100000000D00E2CC100000000BC8B674100000000D00E2CC1'::public.geometry)) NOT VALID;


--
-- TOC entry 6437 (class 2606 OID 84042)
-- Name: hazard_extreme_weather enforce_max_extent_rast; Type: CHECK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE public.hazard_extreme_weather
    ADD CONSTRAINT enforce_max_extent_rast CHECK ((public.st_envelope(rast) OPERATOR(public.@) '0103000020430D0000010000000500000000000000BC8B674100000000D00E2CC100000000BC8B67410000000028CC2AC100000000A4A867410000000028CC2AC100000000A4A8674100000000D00E2CC100000000BC8B674100000000D00E2CC1'::public.geometry)) NOT VALID;


--
-- TOC entry 6448 (class 2606 OID 84059)
-- Name: hazard_flash_flood enforce_max_extent_rast; Type: CHECK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE public.hazard_flash_flood
    ADD CONSTRAINT enforce_max_extent_rast CHECK ((public.st_envelope(rast) OPERATOR(public.@) '0103000020430D0000010000000500000000000000BC8B674100000000D00E2CC100000000BC8B67410000000028CC2AC100000000A4A867410000000028CC2AC100000000A4A8674100000000D00E2CC100000000BC8B674100000000D00E2CC1'::public.geometry)) NOT VALID;


--
-- TOC entry 6459 (class 2606 OID 84074)
-- Name: hazard_flood enforce_max_extent_rast; Type: CHECK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE public.hazard_flood
    ADD CONSTRAINT enforce_max_extent_rast CHECK ((public.st_envelope(rast) OPERATOR(public.@) '0103000020430D0000010000000500000000000000BC8B674100000000D00E2CC100000000BC8B674100000000481A2BC100000000A4A8674100000000481A2BC100000000A4A8674100000000D00E2CC100000000BC8B674100000000D00E2CC1'::public.geometry)) NOT VALID;


--
-- TOC entry 6470 (class 2606 OID 84104)
-- Name: hazard_landslide enforce_max_extent_rast; Type: CHECK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE public.hazard_landslide
    ADD CONSTRAINT enforce_max_extent_rast CHECK ((public.st_envelope(rast) OPERATOR(public.@) '0103000020430D0000010000000500000000000000BC8B674100000000D00E2CC100000000BC8B67410000000028CC2AC100000000A4A867410000000028CC2AC100000000A4A8674100000000D00E2CC100000000BC8B674100000000D00E2CC1'::public.geometry)) NOT VALID;


--
-- TOC entry 6481 (class 2606 OID 84116)
-- Name: hazard_tsunami enforce_max_extent_rast; Type: CHECK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE public.hazard_tsunami
    ADD CONSTRAINT enforce_max_extent_rast CHECK ((public.st_envelope(rast) OPERATOR(public.@) '0103000020430D0000010000000500000000000000BC8B674100000000D00E2CC100000000BC8B67410000000028CC2AC100000000A4A867410000000028CC2AC100000000A4A8674100000000D00E2CC100000000BC8B674100000000D00E2CC1'::public.geometry)) NOT VALID;


--
-- TOC entry 6503 (class 2606 OID 83905)
-- Name: hazard_drought hazard_drought_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_drought
    ADD CONSTRAINT hazard_drought_pkey PRIMARY KEY (rid);


--
-- TOC entry 6506 (class 2606 OID 83907)
-- Name: hazard_earthquake hazard_earthquake_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_earthquake
    ADD CONSTRAINT hazard_earthquake_pkey PRIMARY KEY (rid);


--
-- TOC entry 6509 (class 2606 OID 83909)
-- Name: hazard_extreme_weather hazard_extreme_weather_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_extreme_weather
    ADD CONSTRAINT hazard_extreme_weather_pkey PRIMARY KEY (rid);


--
-- TOC entry 6512 (class 2606 OID 83911)
-- Name: hazard_flash_flood hazard_flash_flood_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_flash_flood
    ADD CONSTRAINT hazard_flash_flood_pkey PRIMARY KEY (rid);


--
-- TOC entry 6515 (class 2606 OID 83913)
-- Name: hazard_flood hazard_flood_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_flood
    ADD CONSTRAINT hazard_flood_pkey PRIMARY KEY (rid);


--
-- TOC entry 6518 (class 2606 OID 83915)
-- Name: hazard_landslide hazard_landslide_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_landslide
    ADD CONSTRAINT hazard_landslide_pkey PRIMARY KEY (rid);


--
-- TOC entry 6521 (class 2606 OID 83917)
-- Name: hazard_tsunami hazard_tsunami_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hazard_tsunami
    ADD CONSTRAINT hazard_tsunami_pkey PRIMARY KEY (rid);


--
-- TOC entry 6504 (class 1259 OID 83918)
-- Name: hazard_drought_st_convexhull_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX hazard_drought_st_convexhull_idx ON public.hazard_drought USING gist (public.st_convexhull(rast));


--
-- TOC entry 6507 (class 1259 OID 83919)
-- Name: hazard_earthquake_st_convexhull_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX hazard_earthquake_st_convexhull_idx ON public.hazard_earthquake USING gist (public.st_convexhull(rast));


--
-- TOC entry 6510 (class 1259 OID 83920)
-- Name: hazard_extreme_weather_st_convexhull_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX hazard_extreme_weather_st_convexhull_idx ON public.hazard_extreme_weather USING gist (public.st_convexhull(rast));


--
-- TOC entry 6513 (class 1259 OID 83921)
-- Name: hazard_flash_flood_st_convexhull_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX hazard_flash_flood_st_convexhull_idx ON public.hazard_flash_flood USING gist (public.st_convexhull(rast));


--
-- TOC entry 6516 (class 1259 OID 83922)
-- Name: hazard_flood_st_convexhull_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX hazard_flood_st_convexhull_idx ON public.hazard_flood USING gist (public.st_convexhull(rast));


--
-- TOC entry 6519 (class 1259 OID 83923)
-- Name: hazard_landslide_st_convexhull_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX hazard_landslide_st_convexhull_idx ON public.hazard_landslide USING gist (public.st_convexhull(rast));


--
-- TOC entry 6522 (class 1259 OID 83924)
-- Name: hazard_tsunami_st_convexhull_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX hazard_tsunami_st_convexhull_idx ON public.hazard_tsunami USING gist (public.st_convexhull(rast));


--
-- TOC entry 6495 (class 1259 OID 84118)
-- Name: sidx_Batas_Kecamatan_Pacitan_geom; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "sidx_Batas_Kecamatan_Pacitan_geom" ON public."Batas_Kecamatan_Pacitan" USING gist (geom);


--
-- TOC entry 6498 (class 1259 OID 84182)
-- Name: sidx_KabupatenPacitan_geom; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "sidx_KabupatenPacitan_geom" ON public."KabupatenPacitan" USING gist (geom);


--
-- TOC entry 6525 (class 1259 OID 84192)
-- Name: sidx_Pemukiman_geom; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "sidx_Pemukiman_geom" ON public."Pemukiman" USING gist (geom);


--
-- TOC entry 6528 (class 1259 OID 100512)
-- Name: sidx_RumahSakit_geom; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX "sidx_RumahSakit_geom" ON public.fasilitas_kesehatan USING gist (geom);


--
-- TOC entry 6501 (class 1259 OID 84150)
-- Name: sidx_analisis_multibencana_geom; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX sidx_analisis_multibencana_geom ON public.analisis_multibencana USING gist (geom);


-- Completed on 2026-12-20 20:43:25

--
-- PostgreSQL database dump complete
--

\unrestrict h9HZTq99qQHt5cAZ2Ip9CN85NcT4zwRt3WpBZEIe0a0SdvcCbn5SymIvum4PCtP


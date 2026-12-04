use crate::{MaterialId, MaterialMesh, MaterialPalette, StlError};
use std::collections::HashMap;
use std::fmt::Write as _;
use std::io::{Cursor, Write as _};
use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipWriter};

pub(crate) fn export_parts_3mf(
    parts: &[(&MaterialMesh, MaterialId)],
    palette: &MaterialPalette,
    model_name: &str,
) -> Result<Vec<u8>, StlError> {
    let content_types = r#"<?xml version="1.0" encoding="UTF-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="model" ContentType="application/vnd.ms-package.3dmanufacturing-3dmodel+xml"/>
</Types>"#;

    let rels = r#"<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Target="/3D/3dmodel.model" Id="rel0" Type="http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel"/>
</Relationships>"#;

    let total_tris: usize = parts.iter().map(|(m, _)| m.triangle_count as usize).sum();
    let mut xml = String::with_capacity(total_tris * 48 + 4096);
    xml.push_str(
        r#"<?xml version="1.0" encoding="UTF-8"?>
<model unit="millimeter" xml:lang="en-US" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02">
  <resources>
    <basematerials id="1">
"#,
    );

    for mat in MaterialId::ALL {
        let color = normalize_hex_color(palette.color_for(mat), "#CCCCCCFF");
        let _ = writeln!(
            xml,
            "      <base name=\"{}\" displaycolor=\"{}\"/>",
            mat.name(),
            color
        );
    }
    xml.push_str("    </basematerials>\n");

    let mut component_ids = Vec::new();
    for &(mesh, mat) in parts {
        if mesh.triangle_count == 0 {
            continue;
        }

        let object_id = 2 + mat.index();
        component_ids.push(object_id);

        let mut vertex_map: HashMap<[u32; 3], u32> = HashMap::new();
        let mut vertices: Vec<[f32; 3]> = Vec::new();
        let mut triangles: Vec<[u32; 3]> = Vec::with_capacity(mesh.triangle_count as usize);

        for tri in mesh.positions.chunks_exact(9) {
            let mut indices = [0_u32; 3];
            for k in 0..3 {
                let v = [tri[k * 3], tri[k * 3 + 1], tri[k * 3 + 2]];
                let key = v.map(|c| if c == 0.0 { 0.0_f32 } else { c }.to_bits());
                let idx = *vertex_map.entry(key).or_insert_with(|| {
                    let next = vertices.len() as u32;
                    vertices.push(v);
                    next
                });
                indices[k] = idx;
            }
            triangles.push(indices);
        }

        let _ = writeln!(
            xml,
            "    <object id=\"{object_id}\" name=\"{}\" type=\"model\" pid=\"1\" pindex=\"{}\">",
            mat.name(),
            mat.index()
        );
        xml.push_str("      <mesh>\n        <vertices>\n");
        for [x, y, z] in &vertices {
            let _ = writeln!(
                xml,
                "          <vertex x=\"{x:.4}\" y=\"{y:.4}\" z=\"{z:.4}\"/>"
            );
        }
        xml.push_str("        </vertices>\n        <triangles>\n");
        for [v1, v2, v3] in &triangles {
            let _ = writeln!(
                xml,
                "          <triangle v1=\"{v1}\" v2=\"{v2}\" v3=\"{v3}\"/>"
            );
        }
        xml.push_str("        </triangles>\n      </mesh>\n    </object>\n");
    }

    let safe_name = xml_escape(model_name);
    let _ = writeln!(
        xml,
        "    <object id=\"10\" name=\"{safe_name}\" type=\"model\">\n      <components>"
    );
    for cid in component_ids {
        let _ = writeln!(xml, "        <component objectid=\"{cid}\"/>");
    }
    xml.push_str(
        r#"      </components>
    </object>
  </resources>
  <build>
    <item objectid="10"/>
  </build>
</model>
"#,
    );

    let mut cursor = Cursor::new(Vec::new());
    {
        let mut zip = ZipWriter::new(&mut cursor);
        let opts = SimpleFileOptions::default().compression_method(CompressionMethod::Deflated);

        for (name, content) in [
            ("[Content_Types].xml", content_types.as_bytes()),
            ("_rels/.rels", rels.as_bytes()),
            ("3D/3dmodel.model", xml.as_bytes()),
        ] {
            zip.start_file(name, opts)
                .map_err(|e| StlError::Export(format!("3MF zip error: {e}")))?;
            zip.write_all(content)
                .map_err(|e| StlError::Export(format!("3MF write error: {e}")))?;
        }

        zip.finish()
            .map_err(|e| StlError::Export(format!("3MF finish error: {e}")))?;
    }

    Ok(cursor.into_inner())
}

fn normalize_hex_color(raw: &str, fallback: &str) -> String {
    let hex = raw.trim().trim_start_matches('#');
    if (hex.len() == 6 || hex.len() == 8) && hex.chars().all(|c| c.is_ascii_hexdigit()) {
        if hex.len() == 6 {
            format!("#{}FF", hex.to_ascii_uppercase())
        } else {
            format!("#{}", hex.to_ascii_uppercase())
        }
    } else {
        fallback.to_string()
    }
}

fn xml_escape(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    for ch in input.chars() {
        match ch {
            '&' => out.push_str("&amp;"),
            '<' => out.push_str("&lt;"),
            '>' => out.push_str("&gt;"),
            '"' => out.push_str("&quot;"),
            '\'' => out.push_str("&apos;"),
            c if !c.is_control() => out.push(c),
            _ => {}
        }
    }
    if out.trim().is_empty() {
        "Ridge".into()
    } else {
        out
    }
}

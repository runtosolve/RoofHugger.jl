// Roof Hugger purlin retrofit report (short, client version) -- the same content as the project calculation
// reports (e.g. HACC York CSS Bldg. 2): existing roof build, purlin geometry, allowable gravity and uplift
// strength, deflection with the failure location, Roof Hugger build, retrofitted strengths and deflections,
// and a summary table. The full design detail is in Report_detailed.typ.
// Data: ../frontend_output/inputs.json, capacity_results.json and figures/**, all written by
// RoofHugger_cFSM.run_all_calculations (see test/working_code.jl).
// Compile from the repository root:  typst compile --root . generate_report/Report.typ

#let inputs = json("../frontend_output/inputs.json")
#let cap    = json("capacity_results.json")
#let ln     = cap.line
#let mat    = cap.detail.roof_hugger_material
#let n_types = calc.max(..ln.assignment)

// ─── FORMAT HELPERS ────────────────────────────────────────────────
// fixed number of decimals
#let _fix(x, d: 3) = {
  if x == none { [---] }
  else {
    let rounded = calc.round(x, digits: d)
    let sign = if rounded < 0 { "-" } else { "" }
    let parts = str(calc.abs(rounded)).split(".")
    let fp = if parts.len() > 1 { parts.at(1) } else { "" }
    while fp.len() < d { fp = fp + "0" }
    [#(sign + parts.at(0) + if d > 0 { "." + fp } else { "" })]
  }
}

// allowable pressure, signed as in the project reports: gravity positive, uplift negative
#let _p(r) = if r.direction == "uplift" { -r.allowable_pressure_psf } else { r.allowable_pressure_psf }

#let _laps(laps) = if laps.len() == 0 [none (single span)] else if laps.dedup().len() == 1 [#_fix(laps.at(0), d: 1) ft each side of each interior support] else [#range(0, laps.len(), step: 2).map(i => str(laps.at(i)) + " + " + str(laps.at(i + 1))).join(", ") ft (left + right side, support by support)]

#let _param_table(caption, rows) = figure(
  kind: table,
  caption: caption,
  table(
    columns: (1.4fr, 2fr),
    stroke: none,
    inset: (x: 5pt, y: 3.5pt),
    table.hline(),
    table.header([*Parameter*], [*Value*], table.hline()),
    ..rows.flatten(),
    table.hline(),
  ),
)

#let _deflection(key) = figure(
  image(cap.figures.at(key + "_deflection", default: cap.figures.at(key)), width: 95%),
  caption: [Vertical deflection along the purlin line, with the governing failure location marked.],
)
// ───────────────────────────────────────────────────────────────────

#set page(
  paper: "us-letter",
  number-align: center,
  margin: (
  top: 1in,
  bottom: 1in,
))

#set par(
  justify: true,
  leading: 8pt
        )

#set heading(numbering: "1.")

#show outline.entry.where(
  level: 1
): it => {
  v(12pt, weak: true)
  strong(it)
}

#show heading: set block(above: 24pt, below: 12pt)

#set page(numbering: none)

// Caption on top and left-aligned for all table figures
#show figure.where(kind: table): set figure.caption(position: top)
#show figure.where(kind: table): it => align(left, it)
#show table: set par(justify: false)

// ── FRONT PAGE ────────────────────────────────────────────────────────────────

#align(center)[
  #image("figures/RoofHugger_Logo.png", width: 60%)
  \
  \
  \
  \

  #text(20pt, weight: "bold")[Roof Retrofit Calculations]\
  #v(4pt)
  #text(14pt)[#ln.roof_hugger]
]

#v(50pt)

// Project details
#grid(
  columns: (150pt, 1fr),
  row-gutter: 15pt,
  [*Project Name:*],      [#inputs.project_name],
  [*Project Reference:*], [#inputs.project_reference],
  [*Project Location:*],  [#inputs.project_location],
  [*Client:*],            [#inputs.client_name],
  [*Design Report Date:*],[#inputs.design_report_date],
  [*Revision No.:*],      [#inputs.at("revision_no.")],
)

#v(1fr)

#pagebreak()
#set page(
  numbering: "1",
  header: context {
    set text(size: 8pt)
    [Roof Retrofit Calculations/#ln.roof_hugger/Page #context counter(page).display() of #context counter(page).final().first()]
    line(length: 100%, stroke: 0.5pt)
  },
  footer: context {
    set text(size: 8pt)
    line(length: 100%, stroke: 0.5pt)
    grid(
      columns: (1fr, auto),
      align: (left + top, right + top),
      [#inputs.project_name (#inputs.project_reference)],
      [Rev. No.: #inputs.at("revision_no.")],
    )
  },
)
#outline(
  title: [Table of Contents],
  target: heading.where(outlined: true),
  indent: auto
)

#pagebreak()
#set text(size: 10pt)

// ════════════════════════════════════════════════════════════════════════════
= Existing roof system
// ════════════════════════════════════════════════════════════════════════════

== Build existing roof

#_param_table([Existing roof system], (
  ([Purlin types],                   [#range(0, ln.purlin_types.len()).map(i => str(i + 1) + ": " + ln.purlin_types.at(i)).join(", ")]),
  ([Spans],                          [#ln.spans_ft.map(x => [#_fix(x, d: 1) ft]).join([, ]) (#ln.spans_ft.len() #if ln.spans_ft.len() == 1 [span] else [spans])]),
  ([Purlin size-to-span assignment], [#ln.assignment.map(str).join(", ")]),
  ([Purlin lap length],              [#_laps(ln.laps_ft)]),
  ([Purlin spacing],                 [#_fix(ln.spacing_ft, d: 1) ft]),
  ([Frame flange width],             [#_fix(ln.frame_flange_width_in, d: 1) in.]),
  ([Roof slope],                     [#_fix(ln.roof_slope * 12, d: 1):12]),
  ([Existing deck],                  [#ln.existing_deck]),
  ([Purlin-to-frame connection],     [#ln.purlin_frame_connection]),
))

== Show purlin geometry

#let _purlin_figs = range(1, n_types + 1).map(k => cap.profiles.at("purlin_type_" + str(k), default: none))
#if _purlin_figs.all(f => f != none) {
  figure(
    grid(
      columns: n_types * (1fr,),
      gutter: 1em,
      .._purlin_figs.map(f => image(f, width: if n_types == 1 { 35% } else { 90% })),
    ),
    caption: if n_types == 1 [Purlin, #ln.purlin_types.at(0).] else [Purlin types #range(1, n_types + 1).map(str).join(", ", last: " and "), left to right.],
  )
} else {
  figure(
    image(cap.profiles.existing_purlin, width: 35%),
    caption: [Existing purlin, #ln.purlin_types.at(0).],
  )
}

== Existing roof system strength: gravity

The existing roof system allowable gravity strength is calculated as #_fix(_p(cap.existing_gravity), d: 1) psf.

== Existing roof system deflection and failure location: gravity

#_deflection("existing_gravity")

== Existing roof system strength: uplift

The existing roof system allowable uplift strength is calculated as #_fix(_p(cap.existing_uplift), d: 1) psf.

== Existing roof system deflection and failure location: uplift

#_deflection("existing_uplift")

#pagebreak()

// ════════════════════════════════════════════════════════════════════════════
= Roof Hugger retrofitted roof system
// ════════════════════════════════════════════════════════════════════════════

== Add Roof Hugger and new roof panel

#_param_table([Roof Hugger and new roof panel], (
  ([Roof Hugger type],                [#ln.roof_hugger]),
  ([New deck],                        [#ln.new_deck]),
  ([Roof Hugger material properties], [$E$ = #_fix(mat.E, d: 1) ksi, $nu$ = #_fix(mat.nu, d: 1), $F_y$ = #_fix(mat.Fy, d: 1) ksi, $F_u$ = #_fix(mat.Fu, d: 1) ksi]),
))

== Show purlin + Roof Hugger

#figure(
  image(cap.profiles.retrofit_assembly, width: 55%),
  caption: [Purlin + Roof Hugger.],
)

== Retrofitted roof system strength: gravity

The retrofitted roof system allowable gravity strength is calculated as #_fix(_p(cap.retrofit_gravity), d: 1) psf.

== Retrofitted roof system deflection and failure location: gravity

#_deflection("retrofit_gravity")

== Retrofitted roof system strength: uplift

The retrofitted roof system allowable uplift strength is calculated as #_fix(_p(cap.retrofit_uplift), d: 1) psf.

== Retrofitted roof system deflection and failure location: uplift

#_deflection("retrofit_uplift")

#pagebreak()

// ════════════════════════════════════════════════════════════════════════════
= Summary
// ════════════════════════════════════════════════════════════════════════════

#figure(
  kind: table,
  caption: [Allowable roof pressure and failure location],
  table(
    columns: 4,
    align: (left, left, right, right),
    stroke: none,
    inset: (x: 6pt, y: 4pt),
    table.hline(),
    table.header([*System*], [*Load case*], [*Allowable pressure (psf)*], [*Failure location (ft)*], table.hline()),
    ..for (system, key) in (("Existing", "existing_gravity"), ("Existing", "existing_uplift"),
                            ("Retrofit", "retrofit_gravity"), ("Retrofit", "retrofit_uplift")) {
      let r = cap.at(key)
      ([#system], [#upper(r.direction.first())#r.direction.slice(1)], [#_fix(_p(r), d: 1)], [#_fix(r.failure_location_ft, d: 1)])
    },
    table.hline(),
  ),
)

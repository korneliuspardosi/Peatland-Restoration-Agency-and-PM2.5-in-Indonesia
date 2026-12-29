*==============================================================================
* ANALISIS LENGKAP: Penetapan prioritas BRG (2016) dan PM2.5 provinsi, 2010-2019
* Satu do-file: deskriptif, DID, event study, uji kuat, bootstrap, randomisasi
* Jalankan dari Stata:  do Code/analisis_lengkap.do
* Atau dari terminal:   stata-mp -b do Code/analisis_lengkap.do
* Butuh paket: reghdfe, outreg2, coefplot, boottest, xtscc, xtcd2, honestdid
*              (yang belum ada dipasang otomatis dari SSC; perlu internet)
* Keluaran: folder hasil/ (tabel Word .doc, grafik .png, .csv)
*==============================================================================
clear all
set more off
set seed 20260117
* IMPORTANT: run from the repository root (the folder that contains Data/ and Code/).
* In Stata first:  cd "path/to/repository"   then:  do Code/analisis_lengkap.do
confirm file "Data/Master_Panel_Data.xlsx"
capture mkdir hasil
capture log close
log using "hasil/analisis_lengkap.log", replace text

* semua angka kunci juga dicatat ke hasil/angka_stata.csv (dibaca paper & dashboard)
tempfile angka
postfile ANGKA str32 kunci double(b se p n lo hi) using `angka', replace
capture program drop catat
program define catat          // koefisien dari regresi terakhir: catat kunci variabel
    args kunci v
    post ANGKA ("`kunci'") (_b[`v']) (_se[`v']) (2*ttail(e(df_r), abs(_b[`v']/_se[`v']))) (e(N)) (.) (.)
end
capture program drop catatlc
program define catatlc        // hasil lincom terakhir: catatlc kunci
    args kunci
    post ANGKA ("`kunci'") (r(estimate)) (r(se)) (r(p)) (e(N)) (r(lb)) (r(ub))
end

foreach p in reghdfe outreg2 coefplot boottest xtscc xtcd2 honestdid {
    capture which `p'
    if _rc ssc install `p', replace
}

*------------------------------------------------------------------------------
* 0. DATA & VARIABEL
*------------------------------------------------------------------------------
import excel "Data/Master_Panel_Data.xlsx", sheet("Master_Panel") firstrow clear
encode provinsi, gen(id)
gen ym = (tahun - 2010)*12 + bulan
xtset id ym
global ctrl "suhu_c hujan_mm angin_ms"
* curah hujan dalam satuan 100 mm agar koefisien terbaca (bulan_kering sudah dihitung dari mm)
replace hujan_mm = hujan_mm / 100
replace hujan_mm_lag1 = hujan_mm_lag1 / 100

gen did_kering = prioritas_x_pasca * bulan_kering
gen ln_pm25    = ln(pm25)
* suku dua arah WAJIB untuk model triple interaction (tidak terserap FE)
gen prio_kering  = prioritas * bulan_kering
gen pasca_kering = pasca * bulan_kering
label var prio_kering        "Prioritas x Bulan kering"
label var pasca_kering       "Pasca-2016 x Bulan kering"
label var pm25               "PM2.5 (ug/m3)"
label var prioritas_x_pasca  "Prioritas x Pasca-2016"
label var did_kering         "Prioritas x Pasca x Bulan kering"
label var bulan_kering       "Bulan kering"
label var suhu_c             "Suhu (C)"
label var hujan_mm           "Hujan (100 mm)"
label var angin_ms           "Kecepatan angin (m/s)"

* kelompok pulau: 1 Sumatra, 2 Kalimantan, 3 Jawa-Bali-Nusa Tenggara,
*                 4 Maluku-Papua, 5 Sulawesi
gen pulau = 4
local p1 `" "Nangroe Aceh Darussalam" "Sumatera Utara" "Sumatera Barat" "Riau" "Jambi" "Sumatera Selatan" "Bengkulu" "Lampung" "Bangka Belitung" "Kepulauan-riau" "'
local p2 `" "Kalimantan Barat" "Kalimantan Tengah" "Kalimantan Selatan" "Kalimantan Timur" "'
local p3 `" "Dki Jakarta" "Banten" "Jawa Barat" "Jawa Tengah" "Daerah Istimewa Yogyakarta" "Jawa Timur" "Bali" "Nusatenggara Barat" "Nusatenggara Timur" "'
local p5 `" "Sulawesi Utara" "Gorontalo" "Sulawesi Tengah" "Sulawesi Barat" "Sulawesi Selatan" "Sulawesi Tenggara" "'
foreach k in 1 2 3 5 {
    foreach n of local p`k' {
        replace pulau = `k' if provinsi == "`n'"
    }
}
gen sumkal = inlist(pulau, 1, 2)

*------------------------------------------------------------------------------
* 1. STATISTIK DESKRIPTIF
*------------------------------------------------------------------------------
tabstat pm25 suhu_c hujan_mm angin_ms api_piksel_hari, by(prioritas) ///
    stat(n mean sd min max) format(%9.2f)
tabstat pm25, by(tahun) stat(mean) format(%9.2f)
table tahun prioritas, statistic(mean pm25) nformat(%9.1f)

preserve
collapse (mean) pm25, by(prioritas tahun)
twoway (line pm25 tahun if prioritas==1, lwidth(medthick)) ///
       (line pm25 tahun if prioritas==0, lpattern(dash) lwidth(medthick)), ///
       xline(2015.5, lpattern(dot)) legend(order(1 "Prioritas BRG" 2 "Non-prioritas")) ///
       ytitle("PM2.5 rata-rata (ug/m3)") xtitle("Tahun")
graph export "hasil/Tren_PM25.png", replace width(1600)
restore

*------------------------------------------------------------------------------
* 2. DID UTAMA  ->  hasil/Tabel_DID.doc
*------------------------------------------------------------------------------
* (1) DID dasar
reghdfe pm25 prioritas_x_pasca, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_DID.doc", replace word dec(3) label ///
    addtext(FE Provinsi, Ya, FE Bulan-Tahun, Ya, Kontrol cuaca, Tidak) ctitle("(1) DID dasar")
catat did1 prioritas_x_pasca

* (2) + kontrol cuaca (estimasi utama)
reghdfe pm25 prioritas_x_pasca $ctrl, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_DID.doc", append word dec(3) label ///
    addtext(FE Provinsi, Ya, FE Bulan-Tahun, Ya, Kontrol cuaca, Ya) ctitle("(2) + Cuaca")
catat did2 prioritas_x_pasca

* (3) efek berbeda di bulan kering
reghdfe pm25 prioritas_x_pasca did_kering prio_kering pasca_kering bulan_kering $ctrl, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_DID.doc", append word dec(3) label ///
    addtext(FE Provinsi, Ya, FE Bulan-Tahun, Ya, Kontrol cuaca, Ya) ctitle("(3) Musiman")
catat mus_basah prioritas_x_pasca
catat mus_interaksi did_kering
lincom prioritas_x_pasca + did_kering        // efek total di bulan kering
catatlc mus_kering

* (4) tanpa tahun kebakaran 2015
reghdfe pm25 prioritas_x_pasca $ctrl if tahun != 2015, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_DID.doc", append word dec(3) label ///
    addtext(FE Provinsi, Ya, FE Bulan-Tahun, Ya, Kontrol cuaca, Ya) ctitle("(4) Tanpa 2015")
catat did4 prioritas_x_pasca

* (5) ln(PM2.5): efek proporsional
reghdfe ln_pm25 prioritas_x_pasca $ctrl, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_DID.doc", append word dec(3) label ///
    addtext(FE Provinsi, Ya, FE Bulan-Tahun, Ya, Kontrol cuaca, Ya) ctitle("(5) ln(PM2.5)")
catat did5 prioritas_x_pasca

*------------------------------------------------------------------------------
* 3. EVENT STUDY (referensi 2014 dan 2013)  ->  Tabel_EventStudy*.doc, *.png
*------------------------------------------------------------------------------
forvalues y = 2010/2019 {
    gen es`y' = prioritas * (tahun == `y')
}

* referensi 2014
reghdfe pm25 es2010 es2011 es2012 es2013 es2015 es2016 es2017 es2018 es2019 $ctrl, ///
    absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_EventStudy.doc", replace word dec(3) ctitle("Event study (ref. 2014)") ///
    addtext(FE Provinsi, Ya, FE Bulan-Tahun, Ya, Kontrol cuaca, Ya)
testparm es2010 es2011 es2012 es2013          // 2010-2013 saja
testparm es2010 es2011 es2012 es2013 es2015   // SEMUA tahun pra-kebijakan (termasuk 2015)
post ANGKA ("pretrend") (r(F)) (.) (r(p)) (r(df_r)) (r(df)) (.)
coefplot, keep(es*) vertical yline(0) xline(5.5, lpattern(dash)) ///
    coeflabels(es2010="2010" es2011="2011" es2012="2012" es2013="2013" es2015="2015" ///
    es2016="2016" es2017="2017" es2018="2018" es2019="2019") ///
    ytitle("Selisih PM2.5 prioritas vs lain (ug/m3)") xtitle("Tahun (referensi 2014)") ///
    ciopts(recast(rcap))
graph export "hasil/EventStudy.png", replace width(1600)

* referensi 2013
reghdfe pm25 es2010 es2011 es2012 es2014 es2015 es2016 es2017 es2018 es2019 $ctrl, ///
    absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_EventStudy_ref2013.doc", replace word dec(3) ctitle("Event study (ref. 2013)") ///
    addtext(FE Provinsi, Ya, FE Bulan-Tahun, Ya, Kontrol cuaca, Ya)
coefplot, keep(es*) vertical yline(0) xline(5.5, lpattern(dash)) ///
    coeflabels(es2010="2010" es2011="2011" es2012="2012" es2014="2014" es2015="2015" ///
    es2016="2016" es2017="2017" es2018="2018" es2019="2019") ///
    ytitle("Selisih PM2.5 prioritas vs lain (ug/m3)") xtitle("Tahun (referensi 2013)") ///
    ciopts(recast(rcap))
graph export "hasil/EventStudy_ref2013.png", replace width(1600)
testparm es2010 es2011 es2012                  // tren pra-kebijakan 2010-2012 (acuan 2013)

*------------------------------------------------------------------------------
* 4. UJI KUAT  ->  hasil/Tabel_Robustness.doc
*------------------------------------------------------------------------------
* (A) model utama
reghdfe pm25 prioritas_x_pasca $ctrl, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness.doc", replace word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(A) Model utama") addtext(Sampel, 33 provinsi)
catat robA prioritas_x_pasca

* (B) pembanding hanya Sumatra-Kalimantan (gambut/api mirip), tanpa Papua
reghdfe pm25 prioritas_x_pasca $ctrl if sumkal, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness.doc", append word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(B) Sumatra-Kalimantan") addtext(Sampel, Sumatra+Kalimantan)
catat robB prioritas_x_pasca

* (C) FE pulau x bulan-tahun (menyerap guncangan regional, mis. El Nino)
reghdfe pm25 prioritas_x_pasca $ctrl, absorb(id pulau#ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness.doc", append word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(C) FE pulau x bulan") addtext(Sampel, 33 provinsi)
catat robC prioritas_x_pasca

* (D) tanpa tahun kebakaran ekstrem 2015 dan 2019
reghdfe pm25 prioritas_x_pasca $ctrl if !inlist(tahun,2015,2019), absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness.doc", append word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(D) Tanpa 2015 & 2019") addtext(Sampel, 33 provinsi)
catat robD prioritas_x_pasca

* (E) FE pulau x bulan-tahun, tanpa 2015 dan 2019
reghdfe pm25 prioritas_x_pasca $ctrl if !inlist(tahun,2015,2019), absorb(id pulau#ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness.doc", append word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(E) Pulau x bulan, tanpa 2015&2019") addtext(Sampel, 33 provinsi)
catat robE prioritas_x_pasca

* (F) plasebo waktu: kebijakan palsu 2013, data 2010-2014
gen plasebo = prioritas * (tahun >= 2013)
label var plasebo "Plasebo: Prioritas x Pasca-2013"
reghdfe pm25 plasebo $ctrl if tahun <= 2014, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness.doc", append word dec(3) label keep(plasebo) ///
    ctitle("(F) Plasebo 2013") addtext(Sampel, 2010-2014)
catat robF plasebo

* (G) musiman tanpa 2015 & 2019
reghdfe pm25 prioritas_x_pasca did_kering prio_kering pasca_kering bulan_kering $ctrl ///
    if !inlist(tahun,2015,2019), absorb(id ym) vce(cluster id)
lincom prioritas_x_pasca + did_kering
catatlc kering_ex1519
catat basah_ex1519 prioritas_x_pasca
catat interaksi_ex1519 did_kering
outreg2 using "hasil/Tabel_Robustness.doc", append word dec(3) label ///
    keep(prioritas_x_pasca did_kering prio_kering pasca_kering bulan_kering) ///
    ctitle("(G) Musiman tanpa 2015&2019") addtext(Sampel, 33 provinsi)

* (H) tanpa dua tahun lonjakan pra-kebijakan 2014 dan 2015 (uji post-hoc, setelah audit)
reghdfe pm25 prioritas_x_pasca $ctrl if !inlist(tahun,2014,2015), absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness.doc", append word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(H) Tanpa 2014 & 2015") addtext(Sampel, 33 provinsi)
catat robH prioritas_x_pasca

* Ketahanan hasil musiman (tidak masuk tabel Word)
di "=== MUSIMAN tanpa 2014 & 2015"
reghdfe pm25 prioritas_x_pasca did_kering prio_kering pasca_kering bulan_kering $ctrl ///
    if !inlist(tahun,2014,2015), absorb(id ym) vce(cluster id)
lincom prioritas_x_pasca + did_kering
catatlc kering_ex1415
catat basah_ex1415 prioritas_x_pasca
catat interaksi_ex1415 did_kering
di "=== MUSIMAN plasebo 2013 (data 2010-2014)"
gen plasebo_kering = plasebo * bulan_kering
gen post13_kering  = (tahun >= 2013) * bulan_kering
reghdfe pm25 plasebo plasebo_kering prio_kering post13_kering bulan_kering $ctrl if tahun <= 2014, ///
    absorb(id ym) vce(cluster id)
lincom plasebo + plasebo_kering
catatlc plasebo_kering

*------------------------------------------------------------------------------
* 5. LEAVE-ONE-OUT: buang satu provinsi perlakuan  ->  hasil/leave_one_out.csv
*------------------------------------------------------------------------------
tempname h
tempfile loo
postfile `h' str30 provinsi_dibuang b se using `loo', replace
levelsof provinsi if prioritas==1, local(tr)
foreach p of local tr {
    quietly reghdfe pm25 prioritas_x_pasca $ctrl if provinsi != "`p'", absorb(id ym) vce(cluster id)
    post `h' ("`p'") (_b[prioritas_x_pasca]) (_se[prioritas_x_pasca])
}
postclose `h'
preserve
use `loo', clear
list, noobs
export delimited using "hasil/leave_one_out.csv", replace
restore

*------------------------------------------------------------------------------
* 6. INFERENSI UNTUK SEDIKIT CLUSTER PERLAKUAN
*------------------------------------------------------------------------------
* 6a. wild cluster bootstrap (Webb), semua tahun dan tanpa 2015&2019
areg pm25 prioritas_x_pasca $ctrl i.ym, absorb(id) vce(cluster id)
boottest prioritas_x_pasca, cluster(id) boottype(wild) weight(webb) reps(9999) nograph
matrix CI = r(CI)
post ANGKA ("boot") (.) (.) (r(p)) (.) (CI[1,1]) (CI[1,2])
areg pm25 prioritas_x_pasca $ctrl i.ym if !inlist(tahun,2015,2019), absorb(id) vce(cluster id)
boottest prioritas_x_pasca, cluster(id) boottype(wild) weight(webb) reps(9999) nograph
matrix CI = r(CI)
post ANGKA ("boot_ex1519") (.) (.) (r(p)) (.) (CI[1,1]) (CI[1,2])

* 6b. inferensi randomisasi: acak 7 provinsi "prioritas" (2000 kali)
quietly reghdfe pm25 prioritas_x_pasca $ctrl, absorb(id ym) vce(cluster id)
scalar b0 = _b[prioritas_x_pasca]
tempfile dataasli ids fk ri
save `dataasli'
keep id
duplicates drop
save `ids'
tempname r
postfile `r' b using `ri', replace
forvalues i = 1/2000 {
    use `ids', clear
    gen u = runiform()
    sort u
    gen fakeprio = (_n <= 7)
    save `fk', replace
    use `dataasli', clear
    quietly merge m:1 id using `fk', keepusing(fakeprio) nogenerate
    quietly gen fakedid = fakeprio * pasca
    quietly reghdfe pm25 fakedid $ctrl, absorb(id ym) vce(cluster id)
    post `r' (_b[fakedid])
}
postclose `r'
use `ri', clear
gen lebih_ekstrem = abs(b) >= abs(b0)
quietly summ lebih_ekstrem
display "acakan yang sama/lebih ekstrem = " r(sum) " dari " r(N)
display "p-value randomisasi (dua sisi), (k+1)/(N+1) = " (r(sum)+1)/(r(N)+1)
* b = jumlah acakan sama/lebih ekstrem, n = jumlah acakan
post ANGKA ("ri") (r(sum)) (.) ((r(sum)+1)/(r(N)+1)) (r(N)) (.) (.)
summ b


*------------------------------------------------------------------------------
* 7. UJI TAMBAHAN SETELAH AUDIT (POST-HOC)  ->  hasil/Tabel_Robustness2.doc
*------------------------------------------------------------------------------
use `dataasli', clear
xtset id ym
gen tetangga = inlist(provinsi, "Sumatera Utara", "Sumatera Barat", "Kepulauan-riau", "Bengkulu", "Lampung", "Bangka Belitung") ///
             | inlist(provinsi, "Kalimantan Timur", "Papua Barat")
label var prioritas_x_pasca "Prioritas x Pasca-2016"

di "=== 7a tren linear per provinsi"
reghdfe pm25 prioritas_x_pasca $ctrl, absorb(id ym id#c.ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness2.doc", replace word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(K) Tren linear provinsi") addtext(Sampel, 33 provinsi)
catat robK prioritas_x_pasca

di "=== 7b cuaca bulan sebelumnya (hindari bad control)"
reghdfe pm25 prioritas_x_pasca suhu_c_lag1 hujan_mm_lag1 angin_ms_lag1, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness2.doc", append word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(L) Cuaca lag 1") addtext(Sampel, 33 provinsi)
catat robL prioritas_x_pasca

di "=== 7c tanpa provinsi tetangga (spillover asap)"
reghdfe pm25 prioritas_x_pasca $ctrl if !tetangga, absorb(id ym) vce(cluster id)
outreg2 using "hasil/Tabel_Robustness2.doc", append word dec(3) label keep(prioritas_x_pasca) ///
    ctitle("(M) Tanpa tetangga") addtext(Sampel, 25 provinsi)
catat robM prioritas_x_pasca

di "=== 7d galat baku Driscoll-Kraay"
xtscc pm25 prioritas_x_pasca $ctrl i.ym, fe lag(3)
catat dk prioritas_x_pasca

di "=== 7e uji Pesaran CD pada residual"
quietly reghdfe pm25 prioritas_x_pasca $ctrl, absorb(id ym) resid
predict double e_res, resid
xtcd2 e_res, noestimation

di "=== 7f HonestDiD (relative magnitudes), event study acuan 2015"
forvalues y = 2010/2019 {
    capture drop es`y'
    gen es`y' = prioritas * (tahun == `y')
}
reghdfe pm25 es2010 es2011 es2012 es2013 es2014 es2016 es2017 es2018 es2019 $ctrl, absorb(id ym) vce(cluster id)
honestdid, pre(1/5) post(6/9) mvec(0.25 0.5 1) delta(rm)
matrix lv = (0.25, 0.25, 0.25, 0.25)
honestdid, pre(1/5) post(6/9) mvec(0.25 0.5 1) delta(rm) l_vec(lv)

di "=== 7g inferensi randomisasi eksak berstrata pulau (statistik t)"
quietly reghdfe pm25 prioritas_x_pasca $ctrl, absorb(id ym) vce(cluster id)
scalar t0 = _b[prioritas_x_pasca] / _se[prioritas_x_pasca]
levelsof id if pulau == 1, local(S)
levelsof id if pulau == 2, local(K)
levelsof id if pulau == 4, local(MP)
local nS : word count `S'
gen byte fk = 0
gen byte fd = 0
tempname rr
tempfile rist
postfile `rr' t b using `rist', replace
forvalues a = 1/`nS' {
    local s1 : word `a' of `S'
    forvalues b = `=`a'+1'/`nS' {
        local s2 : word `b' of `S'
        forvalues c = `=`b'+1'/`nS' {
            local s3 : word `c' of `S'
            foreach dk of local K {
                foreach mp of local MP {
                    quietly replace fk = inlist(id, `s1', `s2', `s3') | (pulau == 2 & id != `dk') | id == `mp'
                    quietly replace fd = fk * pasca
                    quietly reghdfe pm25 fd $ctrl, absorb(id ym) vce(cluster id)
                    post `rr' (_b[fd] / _se[fd]) (_b[fd])
                }
            }
        }
    }
}
postclose `rr'
preserve
use `rist', clear
gen ekstrem = abs(t) >= abs(scalar(t0)) - 1e-9
quietly summ ekstrem
display "RI berstrata: penugasan = " r(N) ", sama/lebih ekstrem (|t|) = " r(sum) ", p = " r(mean)
quietly summ ekstrem
local pRI = r(mean)
local kRI = r(sum)
local nRI = r(N)
quietly summ b
* b = rata-rata koefisien acakan, se = jumlah sama/lebih ekstrem, n = jumlah penugasan
post ANGKA ("ri_strata") (r(mean)) (`kRI') (`pRI') (`nRI') (.) (.)
summ t b
restore

postclose ANGKA
preserve
use `angka', clear
export delimited using "hasil/angka_stata.csv", replace datafmt
restore

log close

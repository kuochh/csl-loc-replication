* 01_data.do - builds the analysis file from the raw data: province-level Intensity from the census
* samples, the CFPS 2010 adult questionnaire, schooling reported in later CFPS waves, the year the 1986
* Compulsory Education Law took effect in each province, exposure, the estimation sample, the
* locus-of-control scales and the controls. No regressions; produces no table of the paper directly.
*   Reads   raw/ipums/ipumsi_00004.dta, raw/ipums/ipumsi_00005.dta            (IPUMS-International)
*           raw/cfps2010/cfps2010adult_202008.dta, raw/cfps2016/cfps2016crossyearid_201807.dta,
*           raw/cfps2018/cfps2018person_201911.dta                            (CFPS)
*   Writes  data/intensity_1990.dta, data/intensity_2000.dta, data/intensity_1993.dta, data/2010.dta,
*           data/2018.dta, data/merged.dta, and the analysis file data/analysis.dta, which every later
*           program reads and none modifies (all individual-level; not distributed)
*   Log     log/01_data.log
* Run time: about 1 minute.
include "do/00_setup.do"
cap log close
log using "$logd/01_data.log", replace text

*===================================================================================================
*=== Intensity by province (census samples) ===
* Province-level Intensity: the share of a reference cohort without completed junior high school
* (IPUMS-International China census samples; educcn < 23 = less than junior high).
*   Reads   raw/ipums/ipumsi_00004.dta   1990 census (age educcn geo1_cn1990 geo2_cn1990)
*           raw/ipums/ipumsi_00005.dta   2000 census (age educcn bplcn)
*   Writes  data/intensity_1990.dta      born 1961-65 (aged 25-29 in 1990), by province of residence;
*                                        Intensity before the 1986 law (Table 1 panel A, Appendix
*                                        Table A9 panel A)
*           data/intensity_2000.dta      born 1961-65 (aged 35-39 in 2000), by province of birth;
*                                        reported in intensity1993_by_province.csv only
*           data/intensity_1993.dta      born 1973-77 (aged 23-27 in 2000), by province of birth;
*                                        Intensity before the 1993 drive: the Intensity of the main
*                                        specification (Figure 1 and every table)
* Province codes are the GB codes used by CFPS; Chongqing (50) is separated from Sichuan in 1990 by
* its prefecture code.
*===================================================================================================
*---------------- 2000 census: born 1961-65 (age 35-39), by province of birth ----------------
use "$raw/ipums/ipumsi_00005.dta", clear
describe, short
tab educcn if age>34 & age<40, missing
label list `: value label educcn'
rename bplcn provinceidage12
tab provinceidage12 if age>34 & age<40, missing
drop if provinceidage12==98
keep if age>17 & age<47
bysort provinceidage12: egen temp1=total(age>34 & age<40)
bysort provinceidage12: egen temp2=total(age>34 & age<40 & educcn<23)
bysort provinceidage12: keep if _n==1
generate intensity2000=temp2/temp1
rename temp1 n2000
keep provinceidage12 intensity2000 n2000
save "$data/intensity_2000.dta", replace

*---------------- 1990 census: born 1961-65 (age 25-29), by province of residence ----------------
use "$raw/ipums/ipumsi_00004.dta", clear
describe, short
tab educcn if age>24 & age<30, missing
rename geo1_cn1990 provinceidage12
replace provinceidage12=50 if geo2_cn1990==51002
keep if age>10 & age<40
bysort provinceidage12: egen temp1=total(age>24 & age<30)
bysort provinceidage12: egen temp2=total(age>24 & age<30 & educcn<23)
bysort provinceidage12: keep if _n==1
generate intensity1990=temp2/temp1
rename temp1 n1990
keep provinceidage12 intensity1990 n1990
save "$data/intensity_1990.dta", replace

*---------------- 2000 census: born 1973-77 (age 23-27), by province of birth ----------------
use age bplcn educcn using "$raw/ipums/ipumsi_00005.dta", clear
drop if bplcn==98
gen byte c7377 = inrange(age, 23, 27)
keep if c7377
assert !missing(educcn)
gen byte nojh = educcn<23
collapse (mean) intensity1993=nojh (count) n1993=nojh, by(bplcn)
rename bplcn prov
list, clean noobs
save "$data/intensity_1993.dta", replace

*===================================================================================================
*=== CFPS 2010 adult questionnaire ===
* The ten locus-of-control statements, family background, place and hukou at birth / age 3 / age 12,
* test scores, interviewer ratings.
*   Reads   raw/cfps2010/cfps2010adult_202008.dta
*   Writes  data/2010.dta (one row per adult respondent)
*
* Locus-of-control statements (questionnaire items N501-N507, M704, M705, M707). Raw codes:
* 1 strongly disagree, 2 disagree, 3 agree, 4 strongly agree, 5 neither agree nor disagree (not read
* out), 6 don't know (not read out), -8 not applicable. They are stored as worded, in the agreement
* direction, for all ten statements:
*     1 strongly disagree, 2 disagree, 3 neither, 4 agree, 5 strongly agree; don't know = missing.
* The raw codes are kept as raw_<item> (counts of each answer, "don't know") and the three other
* statements of the M7 block (M701-M703) as hold_<item>.
*===================================================================================================
use "$raw/cfps2010/cfps2010adult_202008.dta", clear

* raw response codes of the ten statements, before any recoding
foreach var of varlist qn501 qn502 qn503 qn504 qn505 qn506 qn507 qm704 qm705 qm707 {
    tab `var', missing
    clonevar raw_`var' = `var'
}
* the other statements of the M7 block (not part of the scales)
foreach var of varlist qm701 qm702 qm703 {
    tab `var', missing
    clonevar hold_`var' = `var'
}

*---------------- locus of control ----------------
label define locus 1 "Strongly disagree (1)" 2 "Disagree (2)" ///
		3 "Neither agree nor disagree (3)" 4 "Agree (4)" ///
		5 "Strongly Agree (5)"

foreach var of varlist qn501 qn502 qn503 qn504 qn505 qn506 qn507 qm704 qm705 qm707{
	replace `var'=. if `var'==-8 | `var'==6
	replace `var'=`var'+1 if `var'==3 | `var'==4 | `var'==5
	replace `var'=3 if `var'==6
}

* external statements
rename qn501 loc_fsocs
rename qn502 loc_fecon
rename qn506 loc_luck
rename qn507 loc_fconnec
rename qm707 loc_connec
* internal statements
rename qn503 loc_edu
rename qn504 loc_endow
rename qn505 loc_eff
rename qm704 loc_hard
rename qm705 loc_intel

label val loc* locus

*---------------- family background ----------------
rename qa303 hh_faway_3
rename qa304 hh_maway_3
label var hh_faway_3 "Father away 0-3 (dummy)"
label var hh_maway_3 "Mother away 0-3 (dummy)"

rename qa403 hh_faway_12
rename qa404 hh_maway_12
label var hh_faway_12 "Father away 4-12 -(dummy)"
label var hh_maway_12 "Mother away 4-12 (dummy)"

foreach var of varlist hh_*away_*{
	generate temp=`var'
	drop `var'
	generate `var'=0
	replace `var'=1 if temp>6 & temp!=.
	drop temp
}

foreach var of varlist hh_faway_3 hh_maway_3 hh_faway_12 hh_maway_12{
	replace `var'=. if `var'<0
}

generate hh_faway=0
foreach var of varlist hh_faway_3 hh_faway_12 {
	replace hh_faway=1 if `var'==1
}

generate hh_maway=0
foreach var of varlist hh_maway_3 hh_maway_12 {
	replace hh_maway=1 if `var'==1
}

rename feduc hh_fedu
rename meduc hh_medu
label var hh_fedu "Father's education level"
label var hh_medu "Mother's education level"

generate hh_fedu9=.
generate hh_medu9=.
replace hh_fedu9=0 if hh_fedu<3
replace hh_medu9=0 if hh_medu<3
replace hh_fedu9=1 if hh_fedu>=3
replace hh_medu9=1 if hh_medu>=3
label var hh_fedu9 "Father junior high"
label var hh_medu9 "Mother junior high"

rename fparty hh_fcpc
replace hh_fcpc=0 if hh_fcpc!=1
label var hh_fcpc "Dummy Father CPC"
rename mparty hh_mcpc
replace hh_mcpc=0 if hh_mcpc!=1
label var hh_mcpc "Dummy Mother CPC"

generate temp=1
forvalues i=1/15{
	replace temp=0 if qa1age<qb303b_a_`i' & qb302_a_`i'>0
}
rename temp hh_firstborn
label var hh_firstborn "Dummy First Born"

rename qb1 hh_sibling
replace hh_sibling=. if hh_sibling<0
replace hh_firstborn=. if hh_sibling<0
label var hh_sibling "No. of siblings"

*---------------- individual ----------------
rename qa201acode provinceidcurrent_10
rename qa2 farmcurrent_10

rename qa102acode provinceidage0
rename qa102c_code countyidage0

rename qa301acode provinceidage3
rename qa301c_code countyidage3
rename qa302 farmage3

rename qa401acode provinceidage12
rename qa401c_code countyidage12
rename qa402 farmage12

foreach var of varlist farmcurrent_10 farmage3 farmage12{
	generate temp=.
	replace temp=`var'
	replace `var'=.
	replace `var'=0 if temp==3
	replace `var'=1 if temp==1
	drop temp
}

label var farmage12 "Dummy =1 if farm hukou at age 12"
label define farm 1 "Farm hukou at age 12 (1)" 0 "Urban hukou at age 12 (0)"
label val farmage12 farm

rename provcd provinceidcurrent_res_10
rename countyid countyidcurrent_res_10

replace provinceidage3=provinceidage0 if provinceidage3==-8 & qa3==1
replace provinceidage12=provinceidage0 if provinceidage12==-8 & qa4==1

generate dmove12=0
replace dmove12=1 if (provinceidage0!=provinceidage3)|(provinceidage0!=provinceidage12)|(provinceidage3!=provinceidage12)
label var dmove12 "Dummy=1 if moved (province) before age 12"

rename qa1age age

keep pid provinceid* countyid* farm* loc* dmove* hh* mathtest wordtest age ///
	cfps*_best qn508* qm708* qa3 qa4 ///
	raw_q* qz* hold_q*
save "$data/2010.dta", replace
count

*===================================================================================================
*=== CFPS 2018: schooling ===
* Schooling reported in 2018, used to update the schooling of the youngest cohorts (next block).
* Schooling in 2012-2016 comes from the cross-year ID file.
*   Reads   raw/cfps2018/cfps2018person_201911.dta
*   Writes  data/2018.dta
*===================================================================================================
use "$raw/cfps2018/cfps2018person_201911.dta", clear
keep pid cfps2018eduy cfps2018edu
save "$data/2018.dta", replace

*===================================================================================================
*=== Individual file: schooling, the 1986 law, exposure, sample window ===
* CFPS cross-year IDs + 2010 adult file + 2018 schooling; schooling outcomes, school-entry year, the
* year the 1986 Compulsory Education Law took effect in each province, law exposure (treatment),
* Intensity, sample window.
*   Reads   raw/cfps2016/cfps2016crossyearid_201807.dta, data/2010.dta, data/2018.dta,
*           data/intensity_1990.dta, data/intensity_2000.dta
*   Writes  data/merged.dta
* The ten locus-of-control statements are carried over unchanged from the CFPS 2010 block (agreement
* direction: 1 strongly disagree ... 5 strongly agree).
*===================================================================================================
use "$raw/cfps2016/cfps2016crossyearid_201807.dta", clear
merge 1:1 pid using "$data/2010.dta", nogenerate
merge 1:1 pid using "$data/2018.dta", nogenerate

*---------------- schooling ----------------
rename cfps2010edu_best cfps2010edu
replace cfps2010eduy=cfps2010eduy_best if cfps2010eduy==.

generate eduy=.
replace eduy=cfps2010eduy_best

foreach var in cfps2012eduy cfps2014eduy cfps2016eduy cfps2018eduy{
	replace eduy=`var' if eduy<`var' & `var'>=0 & `var'!=. & birthy>1988
}

label var eduy "Years of schooling (most recent survey result)"

generate dedu9=.

replace dedu9=1 if cfps2010edu>=3
replace dedu9=0 if cfps2010edu<3

foreach var in cfps2012edu cfps2014edu cfps2016edu cfps2018edu{
	replace dedu9=1 if `var'>=3 & `var'!=.
}

label var dedu9 "Dummy =1 if completion junior high school"

rename cfps2010edu edu

*---------------- year the 1986 law took effect, by province ----------------
* School year in which nine-year compulsory education took effect in each province. Source: an
* article in China Economic Quarterly, "入學年齡規定會產生教育不平等嗎" (whether school-entry age rules
* create educational inequality).
generate cutoff=.
replace cutoff=1986 if provinceidage12==11 |provinceidage12==13 |provinceidage12==14 ///
		|provinceidage12==21 |provinceidage12==23 |provinceidage12==33 ///
		|provinceidage12==36 |provinceidage12==50 |provinceidage12==51 ///
		|provinceidage12==64
replace cutoff=1987 if provinceidage12==12 |provinceidage12==22 |provinceidage12==31 ///
		|provinceidage12==32 |provinceidage12==34 |provinceidage12==37 ///
		|provinceidage12==41 |provinceidage12==42 |provinceidage12==44 ///
		|provinceidage12==53 |provinceidage12==61
replace cutoff=1988 if provinceidage12==35 |provinceidage12==52 |provinceidage12==65
replace cutoff=1989 if provinceidage12==15 |provinceidage12==63
replace cutoff=1991 if provinceidage12==43 |provinceidage12==45 |provinceidage12==62
replace cutoff=1992 if provinceidage12==46
replace cutoff=1994 if provinceidage12==54
label var cutoff "In what school year is compulsory education effective (province-level)"

drop if birthm<0

* school year of entry to primary school: the cut-off for entry is the age on 31 August, so a child
* born in September enters one school year later than a child born in August of the same year
generate schoolyear=.
replace schoolyear=birthy+7 if birthm>=9
replace schoolyear=birthy+6 if birthm<=8
label var schoolyear "The school year one should enter primary school"

generate birthq=1 if birthm==9 | birthm==10 | birthm==11
replace birthq=2 if birthm==12 | birthm==1 | birthm==2
replace birthq=3 if birthm==3 | birthm==4 | birthm==5
replace birthq=4 if birthm==6 | birthm==7 | birthm==8

* law exposure: share of the nine years of compulsory schooling after the law took effect
generate treatment=.

forvalues i=1/8{
	replace treatment=1-`i'/9 if schoolyear==cutoff-`i'
}

replace treatment=1 if schoolyear>=cutoff
replace treatment=0 if schoolyear<=cutoff-9
label var treatment "Treatment=1 if individual<=6; =0 if>15 on cutoff date"

*---------------- Intensity ----------------
merge m:1 provinceidage12 using "$data/intensity_2000.dta"
drop if _merge==2
drop _merge

merge m:1 provinceidage12 using "$data/intensity_1990.dta"
drop if _merge==2
drop _merge

label var intensity1990 "Ratio of control individuals without 9 years of schooling in a province (1990)"
label var intensity2000 "Ratio of control individuals without 9 years of schooling in a province (2000)"

generate intensity=intensity1990

generate minor=0
replace minor=1 if ethnicity!=1

*---------------- sample window ----------------
* born 1964-1992, interviewed in 2010, same province at birth, age 3 and age 12; Hainan, Tibet,
* Qinghai and Xinjiang excluded (too few respondents)
generate within=0
replace within=1 if birthy>=1964 & birthy<=1992 & indsurvey10==1
replace within=0 if dmove12==1
replace within=0 if provinceidage12<0
replace within=0 if provinceidage12==46| provinceidage12==54| ///
		provinceidage12==63| provinceidage12==65
label var within "Individual is within years relevant for empirical analysis"

replace gender=. if gender==-8
label var gender "Dummy=1 if male"
label define gender 1 "Male (1)" 0 "Female (0)", modify
label val gender gender

generate regionage12=0
replace regionage12=floor(provinceidage12/10)
replace regionage12=. if provinceidage12==-8
label var regionage12 "Region at age 12"

generate did=treatment*intensity

*---------------- test scores ----------------
foreach var of varlist mathtest wordtest{
	generate `var'_raw=`var'
	drop `var'
}

*---------------- province x birth-year cluster ----------------
generate cluster=.
replace cluster=provinceidage12*1000 if provinceidage12!=.
replace cluster=cluster+birthy if birthy!=. & birthy>0
label var cluster "Province-cohort cluster variable"

compress
save "$data/merged.dta", replace

*===================================================================================================
*=== Analysis file ===
* Estimation sample, outcomes, controls, exposure to the 1993 drive and Intensity.
*   Reads   data/merged.dta, data/intensity_1993.dta
*   Writes  data/analysis.dta (read, never modified, by every later program)
*
* Sample. s0: born 1964-1992, interviewed in 2010, same province at birth, age 3 and age 12, in one of
* 25 provinces (previous block; Inner Mongolia is also excluded here). ok_s1 = ok_s3: s0 with
* non-missing schooling and predetermined controls; 16,248 respondents.
*
* Locus of control. Both scales are in the agreement direction (higher = more agreement with the
* statements of that scale):
*   external statements  loc_fsocs loc_fecon loc_fconnec loc_connec loc_luck
*   internal statements  loc_eff loc_edu loc_hard loc_intel loc_endow
*   ext_m3_raw, int_m3_raw   mean of the answered statements (1-5), if at least 3 of 5 were answered
*   ext_m3, int_m3           the same, standardised in s0 (mean 0, SD 1)
*   has_ext_m3, has_int_m3   has a scale score
*   n_dk                     number of the ten statements answered "don't know" (0-10)
*
* Exposure. camp = share of ages 7-15 falling in 1993 or later (0 for cohorts born 1977 or earlier,
* 1 for cohorts born 1986 or later); intensity1993 = share without junior high among people born
* 1973-77 in the province of birth (2000 census); camp_i93 = camp x intensity1993 is the regressor
* of the main specification. byc = birth year - 1978; tr_i93 = byc x intensity1993 (linear
* birth-year trend times Intensity).
*===================================================================================================
use "$data/merged.dta", clear

*---------------- estimation universe ----------------
replace within = 0 if provinceidage12==15
gen byte s0 = within==1
count if s0==1
assert r(N)==16463
rename provinceidage12 prov
replace prov = . if prov<0      // negative codes = not applicable / unknown; never in any sample
rename regionage12 region

*---------------- event time around the year the 1986 law took effect ----------------
gen int k = schoolyear - cutoff
label var k "School-entry year minus CSL effective year (k>=0 fully treated; k<=-9 untreated)"
gen int kbin = max(min(k, 7), -15)
replace kbin = . if missing(k)
gen int kpos = kbin + 15          // 0..22
label var kpos "Binned event time + 15"

*---------------- test scores, standardised in s0 ----------------
foreach v in mathtest wordtest {
    egen `v' = std(`v'_raw) if s0==1
}

*---------------- "don't know" and answer categories of the ten statements ----------------
* Raw codes: 1-2 disagree, 3-4 agree, 5 neither (volunteered), 6 don't know (volunteered; also
* recorded when the respondent did not understand or refused), -8 n/a.
egen byte n_dk      = anycount(raw_q*), values(6)
label var n_dk      "Number of LoC items answered don't know"
local rext raw_qn501 raw_qn502 raw_qn506 raw_qn507 raw_qm707
local rint raw_qn503 raw_qn504 raw_qn505 raw_qm704 raw_qm705
foreach g in ext int {
    egen byte `g'_agree = anycount(`r`g''), values(3 4)
    egen byte `g'_dis   = anycount(`r`g''), values(1 2)
    egen byte `g'_neu   = anycount(`r`g''), values(5)
    gen  byte `g'_dk    = 5 - `g'_agree - `g'_dis - `g'_neu
    assert inrange(`g'_dk, 0, 5)
}
label var ext_agree "External statements agreed with (0-5)"
label var ext_dis   "External statements disagreed with (0-5)"
label var ext_neu   "External statements: neither (0-5)"
label var ext_dk    "External statements: don't know / no answer (0-5)"
label var int_agree "Internal statements agreed with (0-5)"
label var int_dis   "Internal statements disagreed with (0-5)"
label var int_neu   "Internal statements: neither (0-5)"
label var int_dk    "Internal statements: don't know / no answer (0-5)"

* the other three statements of the M7 block (M701-M703), "don't know" count
egen byte hold_dk    = anycount(hold_qm701 hold_qm702 hold_qm703), values(6)
label var hold_dk    "Hold-out statements answered don't know (0-3)"

*---------------- interviewer rating ----------------
gen comp = qz201 if qz201>0
label var comp "Interviewer rating: respondent's comprehension (1-7)"
egen comp_std = std(comp) if s0==1
gen byte male = gender

*---------------- estimation sample ----------------
gen byte ok_s1 = s0==1 & !missing(gender, minor, farmage12, ///
    hh_fedu9, hh_medu9, hh_sibling, hh_faway, hh_maway, hh_firstborn, dedu9, eduy)
count if ok_s1
assert r(N)==16248
compress

*---------------- locus-of-control scales (agreement direction) ----------------
global ext loc_fsocs loc_fecon loc_fconnec loc_connec loc_luck
global int loc_eff loc_edu loc_hard loc_intel loc_endow
foreach v in $ext $int {
    assert inlist(`v', 1, 2, 3, 4, 5) | missing(`v')
}
* direction check against the raw codes: raw 3 (agree) = 4, raw 2 (disagree) = 2, for an external
* and an internal statement
assert loc_luck==4  if raw_qn506==3
assert loc_luck==2  if raw_qn506==2
assert loc_endow==4 if raw_qn504==3
assert loc_endow==2 if raw_qn504==2
egen byte n_ext = rownonmiss($ext)
egen byte n_int = rownonmiss($int)
egen double ext_mean = rowmean($ext)
egen double int_mean = rowmean($int)
gen double ext_m3_raw = ext_mean if n_ext>=3
gen double int_m3_raw = int_mean if n_int>=3
egen double ext_m3 = std(ext_m3_raw) if s0==1
egen double int_m3 = std(int_m3_raw) if s0==1
gen byte has_ext_m3 = !missing(ext_m3) if s0==1
gen byte has_int_m3 = !missing(int_m3) if s0==1
label var ext_m3_raw "External locus of control: mean agreement (1-5), at least 3 of 5 answered"
label var int_m3_raw "Internal locus of control: mean agreement (1-5), at least 3 of 5 answered"
label var ext_m3 "External locus of control (agreement), standardised"
label var int_m3 "Internal locus of control (agreement), standardised"

*---------------- controls: parental education categories (missing = own category) ----------------
foreach p in f m {
    gen byte `p'edu_c = hh_`p'edu
    replace `p'edu_c = 5 if inrange(hh_`p'edu, 5, 8)
    replace `p'edu_c = 9 if missing(hh_`p'edu)
}
gen byte ok_s3 = ok_s1
qui count if ok_s3==1
assert r(N)==16248
assert !missing(k) if ok_s3==1

*---------------- exposure to the 1993 drive x Intensity ----------------
merge m:1 prov using "$data/intensity_1993.dta", keep(master match)
assert _merge==3 if ok_s3==1
drop _merge
gen double camp = min(max(birthy + 15 - 1992, 0), 9)/9
gen double byc = birthy - 1978
gen double camp_i93 = camp*intensity1993
gen double tr_i93   = byc*intensity1993
label var intensity1993 "Intensity: share without junior high, born 1973-77, province of birth (2000 census)"
label var camp "Exposure to the 1993 drive: share of ages 7-15 in 1993 or later"
label var camp_i93 "Exposure x Intensity"
label var tr_i93 "(Birth year - 1978) x Intensity"
tab birthy if ok_s3==1, su(camp)

save "$data/analysis.dta", replace

log close

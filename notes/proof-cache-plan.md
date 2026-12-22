# Never prove again what didn't change: plan  

Per-module signed certificates, built in the steps of section 5. The measurements of section 1 are of main e5e27de plus  
the letter-cycle fix (letters-substituted-once), on the Mac at a load around 6.  

## 1. Where `wap verify`'s time goes  

Every program the theory_verify and theory_elaborate scripts give the verify door (170 programs, 118 s of samples,  
perfmap + /usr/bin/sample on the verify module merged with its types module), outermost inclusive share:  

| share | where |  
|---|---|  
| 98% | typing the program (`program_typed`), every law and obligation inside it |  
| 50.7% | proof search (`proof_by`, `proof_found`: linear arithmetic, induction, the provers' goals) |  
| 28.6% | of that, the kernel run by the search itself (candidate proofs checked, lemmas declared) |  
| 2.1% | the kernel outside the search: checking the definitions and proofs the program ends with |  
| 1.3% | the law verdicts after typing (`typed_verdict`), nearly all of it search too |  

`wap verify lib/logic.wap` takes 2.8 s: 77% typing, 17.6% the kernel entering logic's blocks, no law check at all  
(and_swap is refused while typing: "nothing defines right … of And<a, b>", a separate red).  

So the kernel's checking of finished proofs is about 2%: a cache of checks alone buys little. The time is the  
search. The cache that pays is the one that skips the search, and it needs no trust at all, because the kernel still  
checks what it hands back.  

## 2. Step one, speed: remembered proofs  

- **What**: the proof a search found, by the hash of what it was asked: the statement closed over its scope's  
  variables and the laws a `by` names. A hit hands the proof back without searching; the kernel checks it as it checks  
  any proof, so a stale entry costs one failed check and a search, never a wrong verdict. No dependency set, no  
  signature, no kernel change.  
- **Where in the code**: one place, the prove extension's `TYPES.prove` hook (core/analyze/terms.wap:596 `proof_by`  
  calls it; prove sets it), wrapped by a lookup before the provers and a write after a proof is found.  
  The law verdicts' `statement_proved` (prove/laws.wap:334) goes through the same wrapper.  
- **Key**: the kernel term's own hash (54 bits) of the closed statement, its full text kept beside the proof so a  
  collision is told apart by comparing the two terms. The proof is kept packed (extensions/packed.wap `term_node`).  
- **Cost**: prove about +30 lines (one file), core 0, kernel 0.  
- **Gain**: up to the search's 50% of the theory scripts, less the check of each proof handed back (a few percent).  

### Measured (branch proof-cache-measure, parked)  

Built as above: the proof kept by `--proofs <folder>` (wap verify passes `<seed>/proofs`), its lemmas the provers  
declared on the way kept with it and declared again first. On the 171 programs: no verdict changed, but verify took  
192 s without kept proofs and 440 s with them, cold and warm alike. In one program (`add`, no loop or law of its own):  

- every question is the library's: 12 quiet ones, a loop's measure or a condition, 0.7 s of the run's 1.4 s, the same  
  in every program;  
- writing a proof (term_node, then packed) takes 3 to 5 times its search: proofs of linear arithmetic pack to 35 KB;  
- a hit (read, rebuilt, checked) takes about as long as the search it saves (45 ms against 50 ms);  
- the kernel's hash as the key is not a run's to the next: a hit skips a search, and the ids after it move.  

So a kept proof pays only once it is written and read far faster than through Nodes, and the search verify repeats is  
the library's, the same each time: what the library's certificates (step two) carry, proved once per module.  

## 3. Step two, trust: signed certificates  

What notes/theory.md "Proof certificates" describes: a certificate is the proof, so a question it answers is neither  
searched nor checked, and its proof is never read back: a hit is the key found and the signature good, nothing more.  
Its gain is the whole search and check, about half the theory scripts' time: it is looked up by the question's stable  
key before any search, never at a declaration after the search has run. A certificate holds no proof; a proof is  
written only when asked for, for a second opinion (Lean). Kept proofs (step 3), read back and checked again, are a different cache, not a certificate. A library's proved  
laws travel with it and no program proves them again.  

- **The dependency set D**, recorded by the kernel while it checks one declaration, on its Checker:  
  - kernel/typing.wap:73 `constant_rule`: a constant used, by the hash of its type;  
  - kernel/compute.wap:162 `unfolded` (delta): a constant unfolded, by the hash of its body too;  
  - kernel/compute.wap:60 `eliminated` (iota, a quotient's way out, a text row): the block or quotient, by its hash;  
  - axioms: already kept (kernel/environment.wap:276 `rests_on`); levels: the declaration's own, in its type.  
  Kernel cost: one Checker field and one line at each of the three places, about +4. `declared` (kernel/typing.wap:171)  
  gives its Checker back, or takes a certificate and adds the declaration without checking: about +2.  
- **Where it is used**: core/analyze/terms.wap:102 (a function or law entered), laws.wap:336 and linear.wap:291 (a  
  theorem declared): look the certificate up, else check and write one. Core about +3, extensions about +60 (the record,  
  writing, signing, reading the section and the `.certs` file).  
- **The record**: checker (wap's kernel of hash K, or Lean of its version), the statement's hash S, the proof term's  
  hash, and D as (name, type hash, body hash where unfolded); sha256 over the packed terms (lib/hash.wap), since a  
  certificate leaves the machine.  
- **Where it lives** (the user's decision): a compiled module's certificates in a custom section beside its `wap`  
  section (core/emit/wasm.wap:307 WAP_SECTION); a library source's in a generated, committed `lib/<name>.certs`,  
  written only by `wap verify`; uncommitted work's in the build store (/Volumes/Worktrees/Build/wap-store, else the  
  tree's data/), by hash; never in the source. The types module is the library every program gets, typed in every  
  verify (the questions of `add.wap` are all its own), so its certificates go with the seed: `types/types.certs` and  
  its signature in the seed's folder, published with the seed pre-release (scripts/refresh-seed.sh) and copied into  
  every built wap's seed folder (test/wap/compile.sh); the tree holds only the signers file. A seed folder without  
  them verifies by searching, saying so in a line.  
- **Signing** (checked on the Mac): ed25519 with `ssh-keygen -Y sign -n wap-certificate`, `ssh-keygen -Y verify` against  
  an allowed-signers file; a changed byte fails. OpenSSH 10.5 is on the Mac; Apple's /usr/bin/openssl (LibreSSL) has no  
  ed25519, Homebrew's OpenSSL 4.1 has it, so ssh-keygen is the tool. The private key lives on the Mac only,  
  `~/.ssh/wap_certificates` (mode 600, outside every tree); the public key is committed as  
  `wap/certificates/allowed_signers`, the one key a reader trusts. The cloud suite has no private key: it verifies  
  certificates and keeps its own proofs in its store unsigned, believed by itself only. The native wap verifies through  
  ssh-keygen (it already runs commands, driver.wap `system`); a plain-wap ed25519 verify is possible later (lib/hash.wap  
  has sha512, wap's int is exact), about 150 library lines.  
- **A Lean certificate**: checker "lean <version>" and the export's format version, S the hash of the statement as  
  exported, D the hashes of the exported declarations it rests on (the export writes each one out), signed by the same  
  key after `lake` accepts the file.  
- **What retires a certificate**: the statement's hash or a hash in D no longer the one found now (it simply no longer  
  applies: the statement is proved again); a kernel found unsound is retired by its K, with every certificate it  
  signed. A new kernel retires none.  

## 4. How often the kernel changes  

wap/kernel had 22 commits in the last 7 days (17 landings), two to five a day. Under the rule above that retires  
nothing; what does make entries miss is a change of how terms are packed or hashed, which changes every hash (a miss,  
not a wrong verdict).  

## 5. Build order: per-module certificates  

Each step lands on its own after the all-clear, with its measure in the commit. Lines are net.  

1. **A term writer** (extensions, new file, about 50 lines): a closed kernel term written straight to bytes, each  
   subterm once (shared by the kernel's hash within one write, the bytes read back and their hash compared, so a  
   collision is caught where it is written), constants by name, binders by name; read back into terms whose constants  
   the reader's environment resolves. No Nodes in between. Measure: write and read of every proof the 171 programs find,  
   against term_node + pack and unpack + node_term; the goal is under a tenth of the proofs' search time.  
2. **A stable key** (about 3 lines): the hash of a question's written bytes (its closed statement and the laws its  
   `by` names), names in place of the run's ids, so it is the same in every run and every program. Measure: the same  
   program run twice, the second run's hits equal to the first's questions.  
3. **Kept proofs again on the writer** (the parked branch, rebased in place): none / cold / warm on the 171 programs.  
   It lands only where warm is faster than none; else it stays the certificates' lookup only.  
4. **The dependency set in the kernel** (kernel +6, core +3, as in section 3): D recorded on the Checker at  
   constant_rule, unfolded and eliminated; `declared` takes a certified value without checking it. Measure: the  
   kernel's share of the 171 programs' samples, no more than 1% above today's.  
5. **Certificates** (extensions about +60): the record (checker K, S, D, the axioms the proof rested on), no proof, under sha256 (lib/hash.wap);  
   signed by `ssh-keygen -Y sign -n wap-certificate` with ~/.ssh/wap_certificates (Mac only), verified against the  
   committed wap/certificates/allowed_signers; a compiled module's in a custom section beside its `wap` section, a  
   library's in a generated, committed lib/<name>.certs written by `wap verify` only, uncommitted work's in the build  
   store. A question a used module's certificate answers is neither searched nor checked. Measure: the 171 programs  
   with the library's certificates against none; the goal is the library's share (`add`: 0.7 s of 1.4 s) gone.  
   How it goes together:  
   - One signature per file, not per certificate: `ssh-keygen -Y verify` takes 20 ms on 270 KB. The native wap checks  
     the signatures (the verify program runs no commands) and hands the verify program only the files whose signature  
     holds, `--signed <file>`; it reads a module's file only when a question first names one of the module's constants.  
   - A certificate is written only by `scripts/certify.sh` on the Mac: the types module verified alone first, every  
     certificate it makes into the installed seed's `types/types.certs`; then each library in the order its uses give, the certificates  
     before it loaded, so what it adds is its own, into `lib/<name>.certs`. No question has to say which module asked it.  
   - D is found once, when a certificate is made: the closed proof checked again by a checker that keeps `named`, each  
     dependency kept as its name, the hash of its type's bytes and, where it was computed by, of its value's. A  
     certificate applies where every one still hashes the same; any other is left, and the question searched.  

## 6. What a warm run still misses  

- One "value changed" per program, on its first warm run only: nat's condition is certified after `holds` and `>=`  
  keep their promises, while every warm run asks for it while they are still promised; the warm run's own certificate  
  then hits. It costs one declaration checked again, so it is left as is.  
- One "type changed" on every run of a program whose class has its own `text` (`class person {name:text}` and  
  `text(p:person) := …`): the function is declared twice under one key (`177#4` and `177#7 text (person 177 1:7) ->  
  text`), so the lasting name a certificate gives it finds neither (stage.wap numbered_in), and the trait's `show`  
  calling it is checked again every run. A function of another name is declared once.  
- Quiet questions found unproved are skipped where every source the writing run read hashes the same read anew  
  (`.unproved` beside the certificates file).  

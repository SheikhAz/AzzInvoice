import { useEffect, useState } from "react";
import { Button, Field, Segmented, Select, Icon } from "../components/ui";
import { GstinLookup } from "../components/GstinLookup";
import { Modal } from "../components/Modal";
import { useStore, defaultBiz } from "../store";
import { go, A } from "../lib/router";
import { authApi, bizApi } from "../lib/api";
import { checkGstin, STATE_LIST, invoiceNumber } from "../lib/gst";

const SLIDES = [
  {
    k: "gst",
    title: "GST fills itself in",
    text: "Type a distributor\u2019s GSTIN. The state, the tax split and the place of supply are worked out for you.",
  },
  {
    k: "bill",
    title: "Simple bills too",
    text: "Sell to someone without a GSTIN? Switch to a simple bill. Same steps.",
  },
  {
    k: "offline",
    title: "Ready without signal",
    text: "Every bill saves on your phone first, so a weak connection at the godown never stops you.",
  },
];

// Takes a signed-out visitor to the landing page.
function BackHome() {
  return (
    <A
      to="/"
      className="btn btn--bare btn--icon backhome"
      aria-label="Back to home page"
      title="Back to home page"
    >
      <Icon name="back" />
    </A>
  );
}

function SlideArt({ k }) {
  if (k === "gst")
    return (
      <div className="art art--gst" aria-hidden="true">
        <div className="stock art__card">
          <p className="art__lbl">GSTIN</p>
          <p className="fig art__big">22AAKFS1234A1Z5</p>
        </div>
        <div className="stock art__card art__card--b">
          <p className="art__lbl">Works out</p>
          <p>State 22, Chhattisgarh</p>
          <p>CGST + SGST, same state</p>
        </div>
      </div>
    );
  if (k === "bill")
    return (
      <div className="art art--bill" aria-hidden="true">
        <div className="stock art__card">
          <p className="art__lbl">Tax invoice</p>
          <p className="fig">Taxable 1,000.00</p>
          <p className="fig">CGST 90.00</p>
          <p className="fig">SGST 90.00</p>
        </div>
        <div className="stock art__card art__card--b">
          <p className="art__lbl">Bill</p>
          <p className="fig">Total 1,000.00</p>
        </div>
      </div>
    );
  return (
    <div className="art art--off" aria-hidden="true">
      <div className="stock art__card">
        <p className="art__lbl">Invoice saved</p>
        <p>On this phone</p>
      </div>
      <div className="stock art__card art__card--b">
        <Icon name="cloudoff" size={22} />
        <p>No signal needed</p>
      </div>
    </div>
  );
}

export function Onboarding({ loading }) {
  const { dispatch } = useStore();
  const [i, setI] = useState(-1);
  useEffect(() => {
    if (!loading && i < 0) setI(0);
  }, [loading, i]);
  if (loading || i < 0) {
    return (
      <div className="splash">
        <div className="splash__mark" role="status" aria-label="Loading">
          <h1 className="wordmark">AzzInvoice</h1>
        </div>
      </div>
    );
  }
  const s = SLIDES[i];
  const last = i === SLIDES.length - 1;
  const done = () => {
    dispatch({ type: "onboarded" });
    go("/login");
  };
  return (
    <div className="onboard wrap">
      <div className="onboard__top">
        <div className="backrow">
          <BackHome />
          <span className="wordmark">AzzInvoice</span>
        </div>
        {!last && (
          <button type="button" className="linkbtn" onClick={done}>
            Skip
          </button>
        )}
      </div>
      <div className="onboard__body">
        <SlideArt k={s.k} />
        <div className="onboard__copy" aria-live="polite">
          <h1>{s.title}</h1>
          <p className="lead">{s.text}</p>
        </div>
      </div>
      <div className="onboard__foot">
        <div className="dots" role="group" aria-label="Slides">
          {SLIDES.map((x, n) => (
            <button
              key={x.k}
              type="button"
              className="dots__b"
              aria-label={`Slide ${n + 1} of ${SLIDES.length}`}
              aria-current={n === i ? "step" : undefined}
              onClick={() => setI(n)}
            />
          ))}
        </div>
        {last ? (
          <Button variant="ink" onClick={done}>
            Get started
          </Button>
        ) : (
          <Button variant="card" onClick={() => setI(i + 1)}>
            Next
          </Button>
        )}
      </div>
    </div>
  );
}

export function Auth({ mode }) {
  const { state, dispatch } = useStore();
  const signup = mode === "signup";
  const [login, setLogin] = useState("");
  const [pw, setPw] = useState("");
  const [err, setErr] = useState({});
  const [busy, setBusy] = useState(false);
  const [showPw, setShowPw] = useState(false);

  const submit = async (e) => {
    e.preventDefault();
    const er = {};
    const isMail = login.includes("@");
    if (!isMail && !/^[6-9]\d{9}$/.test(login.replace(/\s/g, "")))
      er.login = "Enter a 10-digit mobile number or an email";
    if (pw.length < 6) er.pw = "At least 6 characters";
    setErr(er);
    if (Object.keys(er).length) {
      document.querySelector('[aria-invalid="true"]')?.focus();
      return;
    }
    setBusy(true);
    try {
      const res = await (signup ? authApi.signup : authApi.login)(
        login.trim(),
        pw,
      );
      const shops = await bizApi.list(res.token).catch(() => []);
      dispatch({
        type: "signin",
        account: { login: res.user.login },
        token: res.token,
        businesses: shops,
      });
      const keepsShop =
        !state.account || state.account.login === res.user.login;
      go(
        shops.length || (keepsShop && state.businesses.length) ? "/" : "/setup",
      );
    } catch (x) {
      const f = x.fields || {};
      setErr({ login: f.login, pw: f.password || (!f.login ? x.message : "") });
      requestAnimationFrame(() =>
        document.querySelector('[aria-invalid="true"]')?.focus(),
      );
    } finally {
      setBusy(false);
    }
  };

  const swap = (to) => {
    if (busy || to === (signup ? "/signup" : "/login")) return;
    setErr({});
    setPw("");
    go(to);
  };

  return (
    <div className="signin wrap">
      <header className="signin__slip">
        <div className="backrow">
          <BackHome />
          <span className="wordmark">AzzInvoice</span>
        </div>
        <div>
          <h1>{signup ? "Create your account" : "Welcome back"}</h1>
          <p>
            {signup
              ? "One account for your shop, or several."
              : "Sign in to your shop."}
          </p>
        </div>
      </header>
      <form className="signin__form" onSubmit={submit} noValidate>
        <Segmented
          className="signin__switch"
          label="Log in or create an account"
          value={mode}
          onChange={(v) => swap(`/${v}`)}
          options={[
            { value: "login", label: "Log in" },
            { value: "signup", label: "Create account" },
          ]}
        />
        <Field
          label="Mobile number or email"
          name="username"
          autoComplete="username"
          inputMode="email"
          value={login}
          onChange={(e) => setLogin(e.target.value)}
          error={err.login}
        />
        <Field
          label="Password"
          error={err.pw}
          hint={signup ? "At least 6 characters" : ""}
        >
          {(p) => (
            <div className="signin__pw">
              <input
                {...p}
                className="input"
                name="password"
                type={showPw ? "text" : "password"}
                autoComplete={signup ? "new-password" : "current-password"}
                value={pw}
                onChange={(e) => setPw(e.target.value)}
              />
              <button
                type="button"
                className="linkbtn signin__show"
                aria-label={showPw ? "Hide password" : "Show password"}
                onClick={() => setShowPw((v) => !v)}
              >
                {showPw ? "Hide" : "Show"}
              </button>
            </div>
          )}
        </Field>
        <Button
          type="submit"
          variant="ink"
          disabled={busy}
          className="btn--block"
        >
          {busy ? "Please wait" : signup ? "Create account" : "Log in"}
        </Button>
      </form>
    </div>
  );
}

/* Business details, shared by the sign-up steps below and the one-page form in Settings. */
function useBusiness(initial) {
  const [b, setB] = useState(initial);
  const [err, setErr] = useState({});
  const set = (patch) => setB((x) => ({ ...x, ...patch }));
  const bank = (patch) =>
    setB((x) => ({ ...x, bank: { ...x.bank, ...patch } }));

  const qr = (file) => {
    if (!file) return;
    if (file.size > 400_000) {
      setErr((e) => ({
        ...e,
        upiQr: "Image is over 400 KB. Use a smaller screenshot.",
      }));
      return;
    }
    const r = new FileReader();
    r.onload = () => {
      set({ upiQr: r.result });
      setErr((e) => ({ ...e, upiQr: "" }));
    };
    r.readAsDataURL(file);
  };
  return { b, set, bank, qr, err, setErr };
}

const CHECKS = {
  gstin: (b) =>
    !b.nonGst &&
    !checkGstin(b.gstin).ok &&
    "Enter a valid GSTIN, or switch to a shop without GST",
  name: (b) => !b.name.trim() && "Enter your shop name",
  stateCode: (b) => !b.stateCode && "Choose the state",
  phone: (b) =>
    !/^[6-9]\d{9}$/.test(b.phone.replace(/\s/g, "")) &&
    "Enter a 10-digit mobile number",
  prefix: (b) => !b.prefix.trim() && "Add a prefix such as 2026-27/",
};
const validate = (b, keys = Object.keys(CHECKS)) =>
  Object.fromEntries(
    keys.map((k) => [k, CHECKS[k](b)]).filter(([, msg]) => msg),
  );
const focusInvalid = () =>
  requestAnimationFrame(() =>
    document.querySelector('[aria-invalid="true"]')?.focus(),
  );
const finished = (b) => ({
  ...b,
  name: b.name.trim(),
  next: Math.max(1, parseInt(b.next, 10) || 1),
});

function GstFields({ b, set, err, setErr, showLabel = true }) {
  return (
    <>
      <Segmented
        showLabel={showLabel}
        label="GST registration"
        value={b.nonGst ? "no" : "yes"}
        onChange={(v) =>
          set({ nonGst: v === "no", gstin: v === "no" ? "" : b.gstin })
        }
        options={[
          { value: "yes", label: "GST registered" },
          { value: "no", label: "No GST" },
        ]}
      />
      {!b.nonGst && (
        <GstinLookup
          value={b.gstin}
          label="Your GSTIN"
          onChange={(v) => {
            set({ gstin: v });
            if (err.gstin) setErr({ ...err, gstin: "" });
          }}
          onResult={(r) =>
            set({
              stateCode: r.stateCode,
              ...(r.legalName ? { name: b.name || r.legalName } : {}),
              ...(r.address ? { address: b.address || r.address } : {}),
            })
          }
        />
      )}
      {err.gstin && (
        <p className="field__msg field__msg--err" role="alert">
          {err.gstin}
        </p>
      )}
    </>
  );
}

function ShopFields({ b, set, err }) {
  return (
    <>
      <div className="grid2">
        <Field
          label="Business name"
          name="org"
          autoComplete="organization"
          value={b.name}
          onChange={(e) => set({ name: e.target.value })}
          error={err.name}
        />
        <Field
          label="Owner name"
          name="name"
          autoComplete="name"
          value={b.owner}
          onChange={(e) => set({ owner: e.target.value })}
        />
      </div>
      <Field
        label="Registered address"
        name="street-address"
        autoComplete="street-address"
        value={b.address}
        onChange={(e) => set({ address: e.target.value })}
      >
        {(p) => (
          <textarea
            className="input input--area"
            rows="2"
            name="address"
            value={b.address}
            onChange={(e) => set({ address: e.target.value })}
            {...p}
          />
        )}
      </Field>
      <div className="grid2">
        <Field label="State" error={err.stateCode}>
          {(p) => (
            <Select
              {...p}
              name="state"
              value={b.stateCode}
              onChange={(e) => set({ stateCode: e.target.value })}
              options={[
                { value: "", label: "Choose state" },
                ...STATE_LIST.map((s) => ({
                  value: s.code,
                  label: `${s.code} ${s.name}`,
                })),
              ]}
            />
          )}
        </Field>
        <Field
          label="Phone"
          name="tel"
          type="tel"
          inputMode="tel"
          autoComplete="tel-national"
          value={b.phone}
          onChange={(e) => set({ phone: e.target.value })}
          error={err.phone}
        />
      </div>
    </>
  );
}

function PayFields({ b, set, bank, qr, err }) {
  return (
    <div className="grid2">
      <Field
        label="Account holder"
        name="bank-holder"
        autoComplete="off"
        value={b.bank.holder}
        onChange={(e) => bank({ holder: e.target.value })}
      />
      <Field
        label="Bank"
        name="bank-name"
        autoComplete="off"
        value={b.bank.bank}
        onChange={(e) => bank({ bank: e.target.value })}
      />
      <Field
        label="Account number"
        name="bank-account"
        inputMode="numeric"
        autoComplete="off"
        value={b.bank.account}
        onChange={(e) => bank({ account: e.target.value.replace(/\D/g, "") })}
      />
      <Field
        label="IFSC"
        name="bank-ifsc"
        autoCapitalize="characters"
        autoComplete="off"
        value={b.bank.ifsc}
        onChange={(e) => bank({ ifsc: e.target.value.toUpperCase() })}
      />
      <Field
        label="UPI ID"
        name="upi"
        autoComplete="off"
        autoCapitalize="none"
        value={b.upi}
        onChange={(e) => set({ upi: e.target.value })}
      />
      <Field
        label="UPI QR image"
        error={err.upiQr}
        hint={b.upiQr ? "QR added" : "A screenshot of your QR"}
      >
        {(p) => (
          <div className="qr">
            <input
              {...p}
              type="file"
              accept="image/*"
              className="input input--file"
              onChange={(e) => qr(e.target.files?.[0])}
            />
            {b.upiQr && (
              <>
                <img src={b.upiQr} alt="Your UPI QR" width="40" height="40" />
                <button
                  type="button"
                  className="linkbtn"
                  onClick={() => set({ upiQr: "" })}
                >
                  Remove
                </button>
              </>
            )}
          </div>
        )}
      </Field>
    </div>
  );
}

function NumberFields({ b, set, err }) {
  return (
    <div className="grid2">
      <Field
        label="Prefix"
        name="prefix"
        autoComplete="off"
        value={b.prefix}
        onChange={(e) => set({ prefix: e.target.value })}
        error={err.prefix}
      />
      <Field
        label="Starting number"
        name="next"
        type="number"
        inputMode="numeric"
        min="1"
        value={b.next}
        onChange={(e) => set({ next: e.target.value })}
        hint={`First bill: ${invoiceNumber(b.prefix, parseInt(b.next, 10) || 1)}`}
      />
    </div>
  );
}

export function BusinessForm({
  initial,
  onSave,
  submitLabel = "Save and continue",
  heading,
}) {
  const form = useBusiness(initial);
  const { b, setErr } = form;

  const submit = (e) => {
    e.preventDefault();
    const er = validate(b);
    setErr(er);
    if (Object.keys(er).length) {
      focusInvalid();
      return;
    }
    onSave(finished(b));
  };

  return (
    <form className="form stock" onSubmit={submit} noValidate>
      <h2>{heading}</h2>
      <GstFields {...form} />
      <ShopFields {...form} />
      <h3 className="form__sub">Where customers pay you</h3>
      <PayFields {...form} />
      <h3 className="form__sub">Invoice numbers</h3>
      <NumberFields {...form} />
      <div className="form__actions">
        <Button type="submit" variant="ink">
          {submitLabel}
        </Button>
      </div>
    </form>
  );
}

const STEPS = [
  { name: "Your shop", checks: ["gstin", "name", "stateCode", "phone"] },
  { name: "Payments", checks: [] },
  { name: "Invoice numbers", checks: ["prefix"] },
];

export function Setup() {
  const { dispatch } = useStore();
  const [initial] = useState(defaultBiz);
  const form = useBusiness(initial);
  const { b, err, setErr } = form;
  const [step, setStep] = useState(0);
  const last = step === STEPS.length - 1;

  const goTo = (n) => {
    setErr({});
    setStep(n);
  };
  useEffect(() => {
    document.querySelector(".modal__body")?.scrollTo(0, 0);
    document.getElementById("setup-step")?.focus();
  }, [step]);

  const submit = (e) => {
    e.preventDefault();
    const er = validate(b, STEPS[step].checks);
    setErr(er);
    if (Object.keys(er).length) {
      focusInvalid();
      return;
    }
    if (!last) return goTo(step + 1);
    dispatch({ type: "saveBiz", biz: finished(b), activate: true });
    go("/");
  };

  const heading = (n, title) => (
    <h3 id="setup-step" tabIndex={-1}>
      <span className="pform__n">{n}</span>
      {title}
    </h3>
  );

  return (
    <div className="auth wrap setup">
      <span className="wordmark">AzzInvoice</span>
      <SlideArt k="gst" />
      <SlideArt k="bill" />
      <Modal
        title="Set up your shop"
        sheenKey={step}
        footer={
          <>
            {step > 0 && (
              <Button key="back" onClick={() => goTo(step - 1)}>
                Back
              </Button>
            )}
            <Button key="next" type="submit" variant="ink" form="setup-form">
              {last ? "Save and continue" : "Continue"}
            </Button>
          </>
        }
      >
        <ol className="steps" aria-label="Progress">
          {STEPS.map((s, n) => (
            <li key={s.name}>
              <span aria-current={n === step ? "step" : undefined}>
                {s.name}
              </span>
            </li>
          ))}
        </ol>
        <form id="setup-form" className="pform" onSubmit={submit} noValidate>
          {step === 0 && (
            <>
              <section className="pform__sec">
                {heading(1, "GST registration")}
                <GstFields {...form} showLabel={false} />
              </section>
              <section className="pform__sec">
                <h3>
                  <span className="pform__n">2</span>About your shop
                </h3>
                <ShopFields {...form} />
              </section>
            </>
          )}
          {step === 1 && (
            <section className="pform__sec">
              {heading(1, "Where customers pay you")}
              <p className="muted pform__tip">
                Optional. You can add this later in Settings.
              </p>
              <PayFields {...form} />
            </section>
          )}
          {step === 2 && (
            <section className="pform__sec">
              {heading(1, "Invoice numbers")}
              <NumberFields {...form} />
            </section>
          )}
        </form>
      </Modal>
    </div>
  );
}
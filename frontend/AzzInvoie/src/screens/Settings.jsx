import { useEffect, useMemo, useRef, useState } from "react";
import { useStore, defaultBiz } from "../store";
import { go, setQuery, useRoute } from "../lib/router";
import {
  Button,
  Empty,
  PageHead,
  Segmented,
  useToast,
  Icon,
} from "../components/ui";
import { BusinessForm } from "./Entry";
import { authApi } from "../lib/api";
import { download, gstr1Rows, toCsv } from "../lib/services";
import { todayISO, fmtDate } from "../lib/gst";
import { getThemePref, setThemePref } from "../lib/theme";
import { PDF_THEMES } from "../lib/pdf";

export function Settings() {
  const { state, business, data, dispatch } = useStore();
  const { query } = useRoute();
  const [theme, setTheme] = useState(getThemePref);
  const toast = useToast();
  const [month, setMonth] = useState(todayISO().slice(0, 7));
  const fileRef = useRef(null);
  const exportRef = useRef(null);
  const editing = query.edit === "1";
  const adding = query.add === "1";

  useEffect(() => {
    if (query.s === "export")
      exportRef.current?.scrollIntoView({ block: "start" });
  }, [query.s]);

  const monthInv = useMemo(
    () => data.invoices.filter((i) => i.date.startsWith(month)),
    [data.invoices, month],
  );
  const gstCount = monthInv.filter((i) => i.mode === "gst").length;
  const hasSample =
    data.invoices.some((i) => i.sample) ||
    data.customers.some((c) => c.sample) ||
    data.products.some((p) => p.sample);

  const exportCsv = () => {
    download(
      `${business.name.replace(/[^A-Za-z0-9 ]/g, "")} GSTR-1 ${month}.csv`,
      toCsv(gstr1Rows(monthInv)),
    );
    toast("CSV downloaded. It opens in Excel.");
  };
  const backup = () => {
    const { status, error, token, sync, ...s } = state; // never put the login token in a file
    download(
      `AzzInvoice backup ${todayISO()}.json`,
      JSON.stringify(s),
      "application/json",
    );
    toast("Backup file downloaded");
  };
  const restore = async (file) => {
    if (!file) return;
    try {
      const j = JSON.parse(await file.text());
      if (j.v !== 1 || !Array.isArray(j.businesses)) throw new Error("shape");
      dispatch({ type: "replace", state: j });
      toast("Backup restored");
    } catch {
      toast("That file is not a AzzInvoice backup");
    }
  };
  const clearSample = () => {
    dispatch({
      type: "seed",
      customers: data.customers.filter((c) => !c.sample),
      products: data.products.filter((p) => !p.sample),
      invoices: data.invoices.filter((i) => !i.sample),
      next: business.next,
    });
    toast("Sample data removed");
  };

  return (
    <>
      <PageHead title="Reports and settings" />

      <section
        className="setsec"
        id="export"
        ref={exportRef}
        aria-labelledby="s-export"
      >
        <h2 id="s-export">Monthly export for your CA</h2>
        <p className="muted">
          Invoice-wise sales with GSTIN, place of supply and tax split, ready
          for GSTR-1 filing.
        </p>
        <div className="setrow">
          <label className="field__label" htmlFor="month">
            Month
          </label>
          <input
            id="month"
            className="input input--auto"
            type="month"
            value={month}
            onChange={(e) => setMonth(e.target.value)}
          />
          <Button icon="download" onClick={exportCsv} disabled={!gstCount}>
            Download CSV
          </Button>
        </div>
        <p className="muted" aria-live="polite">
          {gstCount
            ? `${gstCount} GST invoice${gstCount === 1 ? "" : "s"} in this month.`
            : "No GST invoices in this month. Simple bills are not part of GSTR-1."}
        </p>
      </section>

      <section className="setsec" aria-labelledby="s-biz">
        <h2 id="s-biz">Your businesses</h2>
        <ul className="bizlist">
          {state.businesses.map((b) => (
            <li key={b.id}>
              <span>
                <span className="tbl__name">{b.name}</span>
                <span className="tbl__sub fig">{b.gstin || "No GST"}</span>
              </span>
              {b.id === business.id ? (
                <span className="tag tag--ok">Active</span>
              ) : (
                <Button
                  onClick={() => dispatch({ type: "switchBiz", id: b.id })}
                >
                  Switch to this
                </Button>
              )}
            </li>
          ))}
        </ul>
        <div className="setrow">
          <Button icon="edit" onClick={() => setQuery({ edit: "1", add: "" })}>
            Edit {business.name}
          </Button>
          <Button icon="plus" onClick={() => setQuery({ add: "1", edit: "" })}>
            Add another business
          </Button>
        </div>
        {editing && (
          <BusinessForm
            key={business.id}
            heading="Edit business profile"
            submitLabel="Save changes"
            initial={business}
            onSave={(biz) => {
              dispatch({ type: "saveBiz", biz });
              setQuery({ edit: "" });
              toast("Business profile saved");
            }}
          />
        )}
        {adding && (
          <BusinessForm
            key="new"
            heading="New business"
            submitLabel="Add business"
            initial={defaultBiz()}
            onSave={(biz) => {
              dispatch({ type: "saveBiz", biz, activate: true });
              setQuery({ add: "" });
              go("/");
            }}
          />
        )}
      </section>
      <section className="setsec" aria-labelledby="s-look">
        <h2 id="s-look">Appearance</h2>
        <Segmented
          showLabel
          label="Theme"
          value={theme}
          onChange={(v) => {
            setTheme(v);
            setThemePref(v);
          }}
          options={[
            { value: "light", label: "Light" },
            { value: "dark", label: "Dark" },
            { value: "system", label: "System" },
          ]}
        />
        <p className="muted">
          System follows your phone. Printed and shared bills always stay on
          light paper.
        </p>
      </section>
      <section className="setsec" aria-labelledby="s-pdf">
        <h2 id="s-pdf">Bill PDF colours</h2>
        <div className="pdft" role="radiogroup" aria-label="PDF colour theme">
          {PDF_THEMES.map((t) => {
            const on = (business.pdfTheme || "green") === t.id;
            return (
              <button
                key={t.id}
                type="button"
                role="radio"
                aria-checked={on}
                className="pdft__b"
                onClick={() =>
                  dispatch({
                    type: "saveBiz",
                    biz: { ...business, pdfTheme: t.id },
                  })
                }
              >
                <span
                  className="pdft__sw"
                  style={{
                    "--sw-a": `rgb(${t.band.join(",")})`,
                    "--sw-b": `rgb(${t.accent.join(",")})`,
                  }}
                  aria-hidden="true"
                >
                  <i />
                  <i />
                </span>
                <span>{t.name}</span>
              </button>
            );
          })}
        </div>
        <p className="muted">
          Used for the PDF you download or share. The bill on screen keeps its
          own look.
        </p>
      </section>
      <section className="setsec" aria-labelledby="s-tpl">
        <h2 id="s-tpl">Invoice template and printer</h2>
        <div className="setrow setrow--col">
          <Segmented
            showLabel
            label="Default paper"
            value={business.paper}
            onChange={(v) =>
              dispatch({ type: "saveBiz", biz: { ...business, paper: v } })
            }
            options={[
              { value: "a4", label: "A4" },
              { value: "thermal", label: "Thermal" },
            ]}
          />
          <Segmented
            showLabel
            label="Bank and UPI on bill"
            value={business.showBank ? "on" : "off"}
            onChange={(v) =>
              dispatch({
                type: "saveBiz",
                biz: { ...business, showBank: v === "on" },
              })
            }
            options={[
              { value: "on", label: "Shown" },
              { value: "off", label: "Hidden" },
            ]}
          />
        </div>
        <p className="muted">
          Printing uses your phone or computer’s print dialog. Pick a thermal
          printer there for the roll layout.
        </p>
      </section>

      <section className="setsec" aria-labelledby="s-bak">
        <h2 id="s-bak">Backup and sync</h2>
        <p>
          The app works with no signal. When you are online, customers, products
          and invoices sync to your account and show on your other devices.
        </p>
        <p className="muted">
          {data.invoices.length} invoice{data.invoices.length === 1 ? "" : "s"},{" "}
          {data.customers.length} customer
          {data.customers.length === 1 ? "" : "s"}, {data.products.length}{" "}
          product{data.products.length === 1 ? "" : "s"}.{" "}
          {data.invoices[0]
            ? `Latest bill ${fmtDate(data.invoices[0].date)}.`
            : ""}
        </p>
        <div className="setrow">
          <Button icon="download" onClick={backup}>
            Download backup
          </Button>
          <Button icon="upload" onClick={() => fileRef.current?.click()}>
            Restore from file
          </Button>
          <input
            ref={fileRef}
            type="file"
            accept="application/json"
            hidden
            onChange={(e) => {
              restore(e.target.files?.[0]);
              e.target.value = "";
            }}
          />
          {hasSample && (
            <Button icon="trash" onClick={clearSample}>
              Remove sample data
            </Button>
          )}
        </div>
      </section>

      <section className="setsec setsec--last">
        <Button
          icon="logout"
          onClick={() => {
            authApi.logout().catch(() => {});
            dispatch({ type: "logout" });
            go("/login");
          }}
        >
          Log out
        </Button>
      </section>
    </>
  );
}
export { Empty, Icon };

import { requirePracticeMember } from "@/lib/practice-session";
import { saveService, setServiceActive } from "./actions";

export const metadata = { title: "Service management", robots: { index: false, follow: false } };

export default async function ServicesDashboard({ searchParams }: { searchParams: Promise<{ edit?: string }> }) {
  const { supabase, role } = await requirePracticeMember();
  if (role === "therapist") return <main className="dashboard-overview"><h1>Services</h1><p>Service management is available to practice admins.</p></main>;
  const { data: services } = await supabase.from("services").select("id,name,description,session_mode,duration_minutes,buffer_before_minutes,buffer_after_minutes,price_amount,currency,is_active,is_publicly_bookable,display_order").order("display_order").order("name");
  const { edit } = await searchParams;
  const editing = services?.find((service) => service.id === edit);
  return <main className="service-admin"><div className="service-admin__inner">
    <header className="service-heading"><div><p className="eyebrow">Practice workspace</p><h1>Services</h1><p>Manage session details and public booking visibility.</p></div>{!editing && <a className="button" href="#service-form">Add service</a>}</header>
    <section className="service-list" aria-labelledby="list-title"><div className="service-list__heading"><h2 id="list-title">Your services</h2>{!services?.length && <span>Start by adding a service.</span>}</div>{!services?.length ? <p className="service-empty">Services you add will appear here with their booking status and details.</p> : <div className="service-grid">{services.map((service) => <article className="service-item" key={service.id}><div className="service-item__top"><span className={`service-status${service.is_active ? "" : " service-status--off"}`}>{service.is_active ? "Active" : "Inactive"}</span><span className={`service-visibility${service.is_publicly_bookable ? " service-visibility--public" : ""}`}>{service.is_publicly_bookable ? "Public booking" : "Not public"}</span></div><h3>{service.name}</h3>{service.description && <p>{service.description}</p>}<dl><div><dt>Format</dt><dd>{service.session_mode.replace("_", " ")}</dd></div><div><dt>Duration</dt><dd>{service.duration_minutes} min</dd></div><div><dt>Price</dt><dd>{service.price_amount === null ? "Not set" : `${service.currency} ${service.price_amount}`}</dd></div><div><dt>Buffers</dt><dd>{service.buffer_before_minutes} / {service.buffer_after_minutes} min</dd></div></dl><div className="service-item__actions"><a className="service-action-link" href={`/dashboard/services?edit=${service.id}#service-form`}>Edit service</a><form action={setServiceActive}><input type="hidden" name="id" value={service.id} /><input type="hidden" name="active" value={String(!service.is_active)} /><button type="submit">{service.is_active ? "Deactivate" : "Activate"}</button></form></div></article>)}</div>}</section>
    <details id="service-form" className="service-editor" open={Boolean(editing)}><summary>{editing ? `Edit ${editing.name}` : "Add a service"}</summary>
      <form action={saveService} className="service-form">
        {editing && <input type="hidden" name="id" value={editing.id} />}
        <label className="service-field">Service name<input name="name" required maxLength={120} defaultValue={editing?.name ?? ""} /></label>
        <label className="service-field service-field--wide">Description<textarea name="description" rows={3} defaultValue={editing?.description ?? ""} /></label>
        <label className="service-field">Session format<select name="session_mode" defaultValue={editing?.session_mode ?? "online"}><option value="online">Online</option><option value="in_person">In person</option><option value="both">Online and in person</option></select></label>
        <label className="service-field">Duration in minutes<input type="number" name="duration_minutes" min={15} max={240} step={1} defaultValue={editing?.duration_minutes ?? 50} required /></label>
        <label className="service-field">Price<input type="number" name="price_amount" min={0} step="0.01" defaultValue={editing?.price_amount ?? ""} /></label>
        <label className="service-field">Currency<input name="currency" defaultValue={editing?.currency ?? "INR"} maxLength={3} required /></label>
        <label className="service-field">Buffer before in minutes<input type="number" name="buffer_before_minutes" min={0} max={120} defaultValue={editing?.buffer_before_minutes ?? 0} /></label>
        <label className="service-field">Buffer after in minutes<input type="number" name="buffer_after_minutes" min={0} max={120} defaultValue={editing?.buffer_after_minutes ?? 0} /></label>
        <label className="service-check"><input type="checkbox" name="is_active" defaultChecked={editing?.is_active ?? true} /> Active</label>
        <label className="service-check"><input type="checkbox" name="is_publicly_bookable" defaultChecked={editing?.is_publicly_bookable ?? false} /> Show in public booking</label>
        <div className="service-actions"><button className="button" type="submit">{editing ? "Save changes" : "Create service"}</button>{editing && <a className="button button--quiet" href="/dashboard/services">Cancel</a>}</div>
      </form>
    </details>
  </div></main>;
}

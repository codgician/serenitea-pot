// SPDX-License-Identifier: GPL-2.0
/*
 * Expand BAR1 to 64 GiB on root-port NVIDIA GPUs whose ReBAR capability
 * already advertises 64 GiB (bit 16).
 */
#include <linux/align.h>
#include <linux/module.h>
#include <linux/pci.h>
#include <linux/sizes.h>
#include <linux/slab.h>
#include <linux/string.h>

static char *targets;
module_param(targets, charp, 0400);
MODULE_PARM_DESC(targets, "comma-separated PCI addresses (DDDD:BB:DD.F) of root-port GPUs");

static bool commit;
module_param(commit, bool, 0400);
MODULE_PARM_DESC(commit, "apply the layout (default: dry-run report only)");

#define MAX_EXTRA_PREF64_BARS 2

struct bar1_ctx {
	struct pci_dev *gpu;
	struct pci_dev *port;
	int ctrl;
	u16 cmd;
	u32 orig_ctrl;
	bool locked;
	bool already_64g;
	bool touched;
	int n_extra;
	int extra_idx[MAX_EXTRA_PREF64_BARS];
	struct resource orig_bar1;
	struct resource orig_extra[MAX_EXTRA_PREF64_BARS];
	struct resource orig_win;
};

static int parse_bdf(const char *s, int *dom, int *bus, int *devfn)
{
	unsigned int d, b, dev, fn;
	int n = 0;

	if (sscanf(s, "%x:%x:%x.%x%n", &d, &b, &dev, &fn, &n) != 4 || s[n])
		return -EINVAL;
	if (d > 0xffff || b > 0xff || dev > 0x1f || fn > 7)
		return -EINVAL;

	*dom = d;
	*bus = b;
	*devfn = PCI_DEVFN(dev, fn);
	return 0;
}

static int bar1_control(struct pci_dev *dev)
{
	int cap, n, i;
	u32 ctrl;

	cap = pci_find_ext_capability(dev, PCI_EXT_CAP_ID_REBAR);
	if (!cap)
		return -ENOENT;
	if (pci_read_config_dword(dev, cap + PCI_REBAR_CTRL, &ctrl))
		return -EIO;
	n = (ctrl & PCI_REBAR_CTRL_NBAR_MASK) >> PCI_REBAR_CTRL_NBAR_SHIFT;
	if (!n || n > 6)
		return -EINVAL;
	for (i = 0; i < n; i++) {
		int off = cap + PCI_REBAR_CTRL + i * 8;

		if (pci_read_config_dword(dev, off, &ctrl))
			return -EIO;
		if ((ctrl & PCI_REBAR_CTRL_BAR_IDX) == 1)
			return off;
	}
	return -ENOENT;
}

static bool has_pref64_bar(const struct pci_dev *dev, int bar)
{
	const struct resource *r = &dev->resource[bar];
	unsigned long need = IORESOURCE_MEM | IORESOURCE_PREFETCH | IORESOURCE_MEM_64;

	return resource_size(r) > 0 && (r->flags & need) == need;
}

static bool port_has_other_pref(struct pci_dev *port, struct pci_dev *gpu)
{
	const struct resource *win = &port->resource[PCI_BRIDGE_PREF_MEM_WINDOW];
	struct pci_dev *dev;
	int i;

	if (!port->subordinate || !win->parent)
		return true;

	list_for_each_entry(dev, &port->subordinate->devices, bus_list) {
		if (dev == gpu)
			continue;
		if (dev->subordinate)
			return true;
		for (i = 0; i < PCI_NUM_RESOURCES; i++) {
			if (dev->resource[i].parent == win)
				return true;
		}
	}
	return false;
}

static int collect_gpu_pref_bars(struct bar1_ctx *ctx)
{
	struct pci_dev *gpu = ctx->gpu;
	const struct resource *win = &ctx->port->resource[PCI_BRIDGE_PREF_MEM_WINDOW];
	int i;

	if (!has_pref64_bar(gpu, 1) || gpu->resource[1].parent != win) {
		pci_err(gpu, "bar1_layout: BAR1 is not a 64-bit prefetchable BAR in root-port window\n");
		return -EINVAL;
	}
	ctx->orig_bar1 = gpu->resource[1];
	ctx->n_extra = 0;

	for (i = 0; i < PCI_NUM_RESOURCES; i++) {
		const struct resource *r = &gpu->resource[i];

		if (i == 1 || r->parent != win)
			continue;
		if (i >= PCI_STD_NUM_BARS || !has_pref64_bar(gpu, i) ||
		    ctx->n_extra >= MAX_EXTRA_PREF64_BARS) {
			pci_err(gpu, "bar1_layout: unsupported resource %d %pR in prefetchable window\n",
				i, r);
			return -EINVAL;
		}
		ctx->extra_idx[ctx->n_extra] = i;
		ctx->orig_extra[ctx->n_extra] = *r;
		ctx->n_extra++;
	}
	return 0;
}

static int set_cmd(struct pci_dev *dev, u16 val)
{
	u16 chk = 0;
	u16 mask = PCI_COMMAND_IO | PCI_COMMAND_MEMORY | PCI_COMMAND_MASTER;
	int err;

	err = pci_write_config_word(dev, PCI_COMMAND, val);
	if (err)
		return pcibios_err_to_errno(err);
	err = pci_read_config_word(dev, PCI_COMMAND, &chk);
	if (err)
		return pcibios_err_to_errno(err);
	if ((chk & mask) != (val & mask))
		return -EIO;
	return 0;
}

static int program_window(struct pci_dev *dev)
{
	struct resource *r = &dev->resource[PCI_BRIDGE_PREF_MEM_WINDOW];
	u32 low = ((r->start >> 16) & 0xfff0U) | (r->end & 0xfff00000U) | 0x10001U;
	u32 base_hi = upper_32_bits(r->start);
	u32 lim_hi = upper_32_bits(r->end);
	u32 chk_low = 0, chk_bhi = 0, chk_lhi = 0;
	int err;

	err = pci_write_config_dword(dev, PCI_PREF_LIMIT_UPPER32, 0);
	if (err)
		return pcibios_err_to_errno(err);
	err = pci_write_config_dword(dev, PCI_PREF_MEMORY_BASE, low);
	if (err)
		return pcibios_err_to_errno(err);
	err = pci_write_config_dword(dev, PCI_PREF_BASE_UPPER32, base_hi);
	if (err)
		return pcibios_err_to_errno(err);
	err = pci_write_config_dword(dev, PCI_PREF_LIMIT_UPPER32, lim_hi);
	if (err)
		return pcibios_err_to_errno(err);

	if (pci_read_config_dword(dev, PCI_PREF_MEMORY_BASE, &chk_low) ||
	    pci_read_config_dword(dev, PCI_PREF_BASE_UPPER32, &chk_bhi) ||
	    pci_read_config_dword(dev, PCI_PREF_LIMIT_UPPER32, &chk_lhi))
		return -EIO;
	if ((chk_low & 0xfff1fff1U) != (low & 0xfff1fff1U) ||
	    chk_bhi != base_hi || chk_lhi != lim_hi)
		return -EIO;
	return 0;
}

static int verify_bar(struct pci_dev *dev, int bar)
{
	const struct resource *r = &dev->resource[bar];
	u32 exp_low = lower_32_bits(r->start) |
		      PCI_BASE_ADDRESS_MEM_TYPE_64 | PCI_BASE_ADDRESS_MEM_PREFETCH;
	u32 exp_high = upper_32_bits(r->start);
	u32 chk_low = 0, chk_high = 0;
	int pos = PCI_BASE_ADDRESS_0 + 4 * bar;

	if (pci_read_config_dword(dev, pos, &chk_low) ||
	    pci_read_config_dword(dev, pos + 4, &chk_high))
		return -EIO;
	if ((chk_low & PCI_BASE_ADDRESS_MEM_MASK) != (exp_low & PCI_BASE_ADDRESS_MEM_MASK) ||
	    chk_high != exp_high)
		return -EIO;
	return 0;
}

static int program_bar(struct pci_dev *dev, int bar)
{
	const struct resource *r = &dev->resource[bar];
	u32 low = lower_32_bits(r->start) |
		  PCI_BASE_ADDRESS_MEM_TYPE_64 | PCI_BASE_ADDRESS_MEM_PREFETCH;
	u32 high = upper_32_bits(r->start);
	int pos = PCI_BASE_ADDRESS_0 + 4 * bar;
	int err;

	err = pci_write_config_dword(dev, pos, low);
	if (err)
		return pcibios_err_to_errno(err);
	err = pci_write_config_dword(dev, pos + 4, high);
	if (err)
		return pcibios_err_to_errno(err);
	return verify_bar(dev, bar);
}

static void prepare_window(struct pci_dev *dev, resource_size_t size)
{
	struct resource *r = &dev->resource[PCI_BRIDGE_PREF_MEM_WINDOW];

	r->start = SZ_64G;
	r->end = SZ_64G + size - 1;
	r->flags = IORESOURCE_MEM | IORESOURCE_PREFETCH | IORESOURCE_MEM_64 |
		   IORESOURCE_STARTALIGN | IORESOURCE_UNSET;
}

static void prepare_bar(struct pci_dev *dev, int bar, resource_size_t size)
{
	struct resource *r = &dev->resource[bar];

	r->start = 0;
	r->end = size - 1;
	r->flags = IORESOURCE_MEM | IORESOURCE_PREFETCH | IORESOURCE_MEM_64 |
		   PCI_BASE_ADDRESS_MEM_TYPE_64 | PCI_BASE_ADDRESS_MEM_PREFETCH |
		   IORESOURCE_SIZEALIGN | IORESOURCE_UNSET;
}

static void release_pref_resources(struct bar1_ctx *ctx)
{
	int i;

	if (ctx->gpu->resource[1].parent)
		pci_release_resource(ctx->gpu, 1);
	for (i = 0; i < ctx->n_extra; i++) {
		int idx = ctx->extra_idx[i];

		if (ctx->gpu->resource[idx].parent)
			pci_release_resource(ctx->gpu, idx);
	}
	if (ctx->port->resource[PCI_BRIDGE_PREF_MEM_WINDOW].parent)
		pci_release_resource(ctx->port, PCI_BRIDGE_PREF_MEM_WINDOW);
}

static bool rollback(struct bar1_ctx *ctx)
{
	u32 chk = 0;
	bool ok = true;
	int i, err;

	if (set_cmd(ctx->gpu, ctx->cmd & ~PCI_COMMAND_MEMORY)) {
		pci_err(ctx->gpu, "bar1_layout: rollback failed to disable memory decoding\n");
		return false;
	}

	release_pref_resources(ctx);

	ctx->port->resource[PCI_BRIDGE_PREF_MEM_WINDOW] = ctx->orig_win;
	ctx->port->resource[PCI_BRIDGE_PREF_MEM_WINDOW].parent = NULL;
	ctx->port->resource[PCI_BRIDGE_PREF_MEM_WINDOW].sibling = NULL;
	ctx->port->resource[PCI_BRIDGE_PREF_MEM_WINDOW].child = NULL;
	err = pci_claim_resource(ctx->port, PCI_BRIDGE_PREF_MEM_WINDOW);
	if (err) {
		pci_err(ctx->port, "bar1_layout: rollback failed to reclaim window %pR (%d)\n",
			&ctx->orig_win, err);
		ok = false;
	} else {
		err = program_window(ctx->port);
		if (err) {
			pci_err(ctx->port, "bar1_layout: rollback failed to program window (%d)\n",
				err);
			ok = false;
		}
	}

	err = pci_write_config_dword(ctx->gpu, ctx->ctrl, ctx->orig_ctrl);
	if (err || pci_read_config_dword(ctx->gpu, ctx->ctrl, &chk) ||
	    ((chk ^ ctx->orig_ctrl) & PCI_REBAR_CTRL_BAR_SIZE)) {
		pci_err(ctx->gpu, "bar1_layout: rollback failed to restore ReBAR ctrl\n");
		ok = false;
	}

	ctx->gpu->resource[1] = ctx->orig_bar1;
	ctx->gpu->resource[1].parent = NULL;
	ctx->gpu->resource[1].sibling = NULL;
	ctx->gpu->resource[1].child = NULL;
	err = pci_claim_resource(ctx->gpu, 1);
	if (err || program_bar(ctx->gpu, 1)) {
		pci_err(ctx->gpu, "bar1_layout: rollback failed to restore BAR1 %pR\n",
			&ctx->orig_bar1);
		ok = false;
	}

	for (i = 0; i < ctx->n_extra; i++) {
		int idx = ctx->extra_idx[i];

		ctx->gpu->resource[idx] = ctx->orig_extra[i];
		ctx->gpu->resource[idx].parent = NULL;
		ctx->gpu->resource[idx].sibling = NULL;
		ctx->gpu->resource[idx].child = NULL;
		err = pci_claim_resource(ctx->gpu, idx);
		if (err || program_bar(ctx->gpu, idx)) {
			pci_err(ctx->gpu, "bar1_layout: rollback failed to restore BAR%d %pR\n",
				idx, &ctx->orig_extra[i]);
			ok = false;
		}
	}

	if (ok) {
		if (set_cmd(ctx->gpu, ctx->cmd)) {
			pci_err(ctx->gpu, "bar1_layout: rollback failed to restore PCI_COMMAND\n");
			ok = false;
		}
	} else {
		pci_err(ctx->gpu, "bar1_layout: rollback incomplete; memory decoding left disabled\n");
	}
	return ok;
}

static int prepare_target(struct bar1_ctx *ctx, const char *bdf,
			  struct bar1_ctx *prev, int n_prev)
{
	struct pci_dev *gpu, *port;
	u32 sizes;
	int dom, bus, devfn, err, i;

	err = parse_bdf(bdf, &dom, &bus, &devfn);
	if (err) {
		pr_err("bar1_layout: invalid PCI address '%s'\n", bdf);
		return err;
	}

	gpu = pci_get_domain_bus_and_slot(dom, bus, devfn);
	if (!gpu) {
		pr_err("bar1_layout: %s not found\n", bdf);
		return -ENODEV;
	}
	ctx->gpu = gpu;

	if (gpu->vendor != PCI_VENDOR_ID_NVIDIA) {
		pci_err(gpu, "bar1_layout: vendor 0x%04x is not NVIDIA\n", gpu->vendor);
		return -ENODEV;
	}

	for (i = 0; i < n_prev; i++) {
		if (prev[i].gpu == gpu) {
			pci_err(gpu, "bar1_layout: duplicate target\n");
			return -EINVAL;
		}
	}

	pci_dev_lock(gpu);
	ctx->locked = true;

	port = gpu->bus ? gpu->bus->self : NULL;
	if (!port || !pci_is_pcie(port) ||
	    pci_pcie_type(port) != PCI_EXP_TYPE_ROOT_PORT ||
	    port->subordinate != gpu->bus) {
		pci_err(gpu, "bar1_layout: parent bridge is not a PCIe root port\n");
		return -EINVAL;
	}
	if (port_has_other_pref(port, gpu)) {
		pci_err(gpu, "bar1_layout: root port %s shares prefetchable window with another device\n",
			pci_name(port));
		return -EBUSY;
	}

	for (i = 0; i < n_prev; i++) {
		if (prev[i].port == port) {
			pci_err(gpu, "bar1_layout: duplicate root port %s\n", pci_name(port));
			return -EINVAL;
		}
	}
	ctx->port = port;

	err = collect_gpu_pref_bars(ctx);
	if (err)
		return err;

	ctx->orig_win = port->resource[PCI_BRIDGE_PREF_MEM_WINDOW];
	sizes = pci_rebar_get_possible_sizes(gpu, 1);

	pci_info(gpu, "bar1_layout: %s BAR1=%pR (64GiB possible: %s) port=%s win=%pR\n",
		 commit ? "COMMIT" : "dry-run", &ctx->orig_bar1,
		 (sizes & BIT(16)) ? "yes" : "no", pci_name(port), &ctx->orig_win);

	if (!commit)
		return 0;

	if (pci_read_config_word(gpu, PCI_COMMAND, &ctx->cmd)) {
		pci_err(gpu, "bar1_layout: failed to read PCI_COMMAND\n");
		return -EIO;
	}
	if (gpu->driver || (ctx->cmd & PCI_COMMAND_MASTER)) {
		pci_err(gpu, "bar1_layout: GPU is active or bound to a driver\n");
		return -EBUSY;
	}

	if (resource_size(&ctx->orig_bar1) == SZ_64G) {
		pci_info(gpu, "bar1_layout: BAR1 is already 64 GiB\n");
		ctx->already_64g = true;
		return 0;
	}

	ctx->ctrl = bar1_control(gpu);
	if (ctx->ctrl < 0 || !(sizes & BIT(16))) {
		pci_err(gpu, "bar1_layout: 64 GiB BAR1 capability not advertised\n");
		return -EINVAL;
	}
	if (pci_read_config_dword(gpu, ctx->ctrl, &ctx->orig_ctrl)) {
		pci_err(gpu, "bar1_layout: failed to read ReBAR control register\n");
		return -EIO;
	}
	return 0;
}

static int commit_target(struct bar1_ctx *ctx)
{
	struct pci_dev *gpu = ctx->gpu;
	struct pci_dev *port = ctx->port;
	resource_size_t extra_total = 0, win_size;
	u32 val, chk = 0;
	int i, err;

	if (ctx->already_64g)
		return 0;

	for (i = 0; i < ctx->n_extra; i++)
		extra_total += resource_size(&ctx->orig_extra[i]);
	win_size = ALIGN((resource_size_t)SZ_64G + extra_total, SZ_1M);

	err = set_cmd(gpu, ctx->cmd & ~PCI_COMMAND_MEMORY);
	if (err) {
		pci_err(gpu, "bar1_layout: failed to disable memory decoding (%d)\n", err);
		if (set_cmd(gpu, ctx->cmd))
			pci_err(gpu, "bar1_layout: failed to restore PCI_COMMAND\n");
		return err;
	}
	ctx->touched = true;

	release_pref_resources(ctx);

	val = (ctx->orig_ctrl & ~PCI_REBAR_CTRL_BAR_SIZE) |
	      (16U << PCI_REBAR_CTRL_BAR_SHIFT);
	err = pci_write_config_dword(gpu, ctx->ctrl, val);
	if (err || pci_read_config_dword(gpu, ctx->ctrl, &chk) ||
	    ((chk & PCI_REBAR_CTRL_BAR_SIZE) >> PCI_REBAR_CTRL_BAR_SHIFT) != 16U) {
		pci_err(gpu, "bar1_layout: ReBAR size=16 write did not stick (ctrl=0x%08x)\n", chk);
		return -EIO;
	}

	prepare_window(port, win_size);
	err = pci_assign_resource(port, PCI_BRIDGE_PREF_MEM_WINDOW);
	if (err) {
		pci_err(port, "bar1_layout: failed to assign %llu MiB bridge window (%d)\n",
			(unsigned long long)(win_size >> 20), err);
		return err;
	}

	prepare_bar(gpu, 1, SZ_64G);
	err = pci_assign_resource(gpu, 1);
	if (!err)
		err = verify_bar(gpu, 1);
	if (err) {
		pci_err(gpu, "bar1_layout: failed to assign 64 GiB BAR1 (%d)\n", err);
		return err;
	}

	for (i = 0; i < ctx->n_extra; i++) {
		int idx = ctx->extra_idx[i];
		resource_size_t sz = resource_size(&ctx->orig_extra[i]);

		prepare_bar(gpu, idx, sz);
		err = pci_assign_resource(gpu, idx);
		if (!err)
			err = verify_bar(gpu, idx);
		if (err) {
			pci_err(gpu, "bar1_layout: failed to assign BAR%d (%d)\n", idx, err);
			return err;
		}
	}

	err = program_window(port);
	if (err) {
		pci_err(port, "bar1_layout: failed to program bridge window (%d)\n", err);
		return err;
	}

	err = set_cmd(gpu, ctx->cmd);
	if (err) {
		pci_err(gpu, "bar1_layout: failed to restore PCI_COMMAND (%d)\n", err);
		return err;
	}

	pci_info(gpu, "bar1_layout: committed 64 GiB BAR1=%pR win=%pR\n",
		 &gpu->resource[1], &port->resource[PCI_BRIDGE_PREF_MEM_WINDOW]);
	return 0;
}

static int __init layout_init(void)
{
	struct bar1_ctx *ctxs = NULL;
	char *copy = NULL, *p, *tok;
	int n = 0, i = 0, err = 0;

	if (!targets || !*targets) {
		pr_err("bar1_layout: targets parameter required (e.g. targets=DDDD:BB:DD.F)\n");
		return -EINVAL;
	}

	for (p = targets; *p; p++)
		if (*p == ',')
			n++;
	n++;

	ctxs = kcalloc(n, sizeof(*ctxs), GFP_KERNEL);
	copy = kstrdup(targets, GFP_KERNEL);
	if (!ctxs || !copy) {
		kfree(copy);
		kfree(ctxs);
		return -ENOMEM;
	}

	pci_lock_rescan_remove();

	p = copy;
	while ((tok = strsep(&p, ",")) != NULL) {
		if (!*tok) {
			pr_err("bar1_layout: empty entry in targets\n");
			err = -EINVAL;
			goto out_unlock;
		}
		err = prepare_target(&ctxs[i], tok, ctxs, i);
		i++;
		if (err)
			goto out_unlock;
	}

	if (!commit)
		goto out_unlock;

	for (i = 0; i < n; i++) {
		err = commit_target(&ctxs[i]);
		if (err) {
			int j;

			for (j = i; j >= 0; j--) {
				if (ctxs[j].touched)
					rollback(&ctxs[j]);
			}
			goto out_unlock;
		}
	}

out_unlock:
	for (i = n - 1; i >= 0; i--) {
		if (ctxs[i].locked)
			pci_dev_unlock(ctxs[i].gpu);
		if (ctxs[i].gpu)
			pci_dev_put(ctxs[i].gpu);
	}
	pci_unlock_rescan_remove();
	kfree(copy);
	kfree(ctxs);
	return err;
}

static void __exit layout_exit(void) {}

module_init(layout_init);
module_exit(layout_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Generic 64 GiB BAR1 root-port layout for unlocked NVIDIA GPUs");

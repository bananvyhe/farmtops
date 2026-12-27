<script setup>
import { computed, onMounted, reactive, ref, watch } from "vue"
import { api } from "../api"
import { sessionState } from "../useSession"
import GameIntelligenceAdmin from "../components/GameIntelligenceAdmin.vue"
import GameCatalogAdmin from "../components/GameCatalogAdmin.vue"
import AdminPagination from "../components/AdminPagination.vue"

const users = ref([])
const userPage = ref(1)
const userPageSize = ref(25)
const tariffPage = ref(1)
const tariffPageSize = ref(25)
const userSearch = ref("")
const filteredUsers = computed(() => users.value.filter(user =>
  user.email.toLowerCase().includes((userSearch.value || "").trim().toLowerCase())))
const visibleUsers = computed(() => filteredUsers.value.slice(
  (userPage.value - 1) * userPageSize.value, userPage.value * userPageSize.value))
const visibleTariffs = computed(() => tariffs.value.slice(
  (tariffPage.value - 1) * tariffPageSize.value, tariffPage.value * tariffPageSize.value))
watch([() => filteredUsers.value.length, userPageSize], () => {
  userPage.value = Math.min(userPage.value, Math.max(1, Math.ceil(filteredUsers.value.length / userPageSize.value)))
})
watch([() => tariffs.value.length, tariffPageSize], () => {
  tariffPage.value = Math.min(tariffPage.value, Math.max(1, Math.ceil(tariffs.value.length / tariffPageSize.value)))
})
const tariffs = ref([])
const error = ref("")
const queueMessage = ref("")
const queueBusy = ref(false)
const tariffForm = reactive({
  name: "",
  monthly_price_rubles: "",
  billing_period_days: 30,
  description: "",
  active: true
})

const formatCurrency = (cents) =>
  new Intl.NumberFormat("ru-RU", { style: "currency", currency: "RUB" }).format((cents || 0) / 100)

async function loadAdmin() {
  try {
    const [usersData, tariffsData] = await Promise.all([api.adminUsers(), api.adminTariffs()])
    users.value = usersData.users
    tariffs.value = tariffsData.tariffs
  } catch (err) {
    error.value = err.message
  }
}

async function saveUser(user) {
  try {
    const data = await api.updateAdminUser(user.id, {
      role: user.role,
      tariff_id: user.tariff_id,
      hourly_rate_cents: user.manual_hourly_rate_cents,
      active: user.active
    })
    Object.assign(user, data.user)
  } catch (err) {
    error.value = err.message
  }
}

async function deleteUser(user) {
  if (!window.confirm(`Удалить пользователя ${user.email}? Все его данные будут удалены.`)) return

  try {
    await api.deleteAdminUser(user.id)
    users.value = users.value.filter((candidate) => candidate.id !== user.id)
  } catch (err) {
    error.value = err.message
  }
}

async function createTariff() {
  try {
    await api.createTariff({
      ...tariffForm,
      monthly_price_cents: Math.round(Number(tariffForm.monthly_price_rubles || 0) * 100)
    })
    tariffForm.name = ""
    tariffForm.monthly_price_rubles = ""
    tariffForm.billing_period_days = 30
    tariffForm.description = ""
    tariffForm.active = true
    await loadAdmin()
  } catch (err) {
    error.value = err.message
  }
}

async function deleteTariff(tariff) {
  if (!window.confirm(`Удалить тариф "${tariff.name}"?`)) return

  try {
    await api.deleteTariff(tariff.id)
    await loadAdmin()
  } catch (err) {
    error.value = err.message
  }
}

async function kickNewsQueue() {
  queueBusy.value = true
  queueMessage.value = ""
  try {
    await api.kickNewsQueue()
    queueMessage.value = "Очередь запущена"
  } catch (err) {
    error.value = err.message
  } finally {
    queueBusy.value = false
  }
}

onMounted(loadAdmin)
</script>

<template>
  <v-theme-provider theme="dark" tag="main" with-background class="page-grid admin-page" v-if="sessionState.user?.role === 'admin'">
    <GameCatalogAdmin />
    <GameIntelligenceAdmin />
    <section class="card card-wide">
      <h2>Новости</h2>
      <button :disabled="queueBusy" @click="kickNewsQueue">{{ queueBusy ? "Запуск…" : "Пинок очереди" }}</button>
      <span v-if="queueMessage">{{ queueMessage }}</span>
    </section>
    <section class="card">
      <h2>Месячные тарифы</h2>
      <v-table>
        <thead><tr><th>Название</th><th>Цена в месяц</th><th>Списание в час</th><th>Дней</th><th></th></tr></thead>
        <tbody>
          <tr v-for="tariff in visibleTariffs" :key="tariff.id">
            <td>{{ tariff.name }}</td>
            <td>{{ formatCurrency(tariff.monthly_price_cents) }}</td>
            <td>{{ formatCurrency(tariff.hourly_rate_cents) }}</td>
            <td>{{ tariff.billing_period_days }}</td>
            <td>
              <v-btn
                icon="$delete"
                variant="tonal"
                color="error"
                size="small"
                aria-label="Удалить тариф"
                title="Удалить тариф"
                @click="deleteTariff(tariff)"
              />
            </td>
          </tr>
        </tbody>
      </v-table>
      <AdminPagination v-model:page="tariffPage" v-model:size="tariffPageSize" :total="tariffs.length" />
    </section>

    <section class="card">
      <h2>Новый тариф</h2>
      <div class="form-grid">
        <input v-model="tariffForm.name" placeholder="Название" />
        <input v-model="tariffForm.monthly_price_rubles" type="number" min="0" step="0.01" placeholder="Цена в месяц, руб." />
        <input v-model="tariffForm.billing_period_days" type="number" min="1" step="1" placeholder="Дней" />
        <textarea v-model="tariffForm.description" rows="3" placeholder="Описание"></textarea>
        <label class="checkbox">
          <input v-model="tariffForm.active" type="checkbox" />
          Активен
        </label>
        <button @click="createTariff">Добавить тариф</button>
      </div>
    </section>

    <section class="card card-wide">
      <h2>Пользователи</h2>
      <v-text-field v-model="userSearch" label="Поиск по e-mail" clearable density="compact"
        variant="outlined" hide-details class="mb-3" @update:model-value="userPage = 1" />
      <v-table>
        <thead><tr><th>E-mail</th><th>Роль</th><th>Тариф</th><th>Ручное списание</th><th>Баланс</th><th>Шарды</th><th>Активен</th><th></th><th></th></tr></thead>
        <tbody>
          <tr v-for="user in visibleUsers" :key="user.id">
            <td>{{ user.email }}</td>
            <td>
              <select v-model="user.role">
                <option value="admin">admin</option>
                <option value="user">user</option>
                <option value="client">client</option>
              </select>
            </td>
            <td>
              <select v-model="user.tariff_id">
                <option :value="null">Индивидуальный</option>
                <option v-for="tariff in tariffs" :key="tariff.id" :value="tariff.id">{{ tariff.name }}</option>
              </select>
            </td>
            <td><input v-model="user.manual_hourly_rate_cents" type="number" min="0" step="1" /></td>
            <td>{{ formatCurrency(user.balance_cents) }}</td>
            <td>
              <div v-if="user.shard_subscriptions?.length">
                <div v-for="subscription in user.shard_subscriptions" :key="`${user.id}-${subscription.shard_id}-${subscription.layer_id}`">
                  {{ subscription.game_name }} / {{ subscription.shard_name }} / слой {{ subscription.layer_index }} / {{ subscription.shard_status }}
                </div>
              </div>
              <span v-else>—</span>
            </td>
            <td><input v-model="user.active" type="checkbox" /></td>
            <td><button @click="saveUser(user)">Сохранить</button></td>
            <td>
              <v-btn
                icon="$delete"
                variant="tonal"
                color="error"
                size="small"
                aria-label="Удалить пользователя"
                title="Удалить пользователя"
                @click="deleteUser(user)"
              />
            </td>
          </tr>
        </tbody>
      </v-table>
      <AdminPagination v-model:page="userPage" v-model:size="userPageSize" :total="filteredUsers.length" />
    </section>
    <p v-if="error" class="error">{{ error }}</p>
  </v-theme-provider>
</template>
